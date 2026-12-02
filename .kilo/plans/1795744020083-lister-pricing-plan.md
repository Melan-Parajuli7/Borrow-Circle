# Lister-Defined Pricing Plan (Deposit, Per-Day Charge, Insurance)

## Overview
Replace hardcoded deposit/insurance rates with **lister-defined pricing** set at item creation. When a borrow request is approved, the system calculates totals based on the lister's rates and the borrow duration.

---

## Current State

| Component | Current Behavior |
|-----------|------------------|
| **Item** | `item_value` only (DECIMAL) |
| **Loan** | `deposit_amount`, `insurance_amount` + payment tracking |
| **Deposit Calc** | Hardcoded 20% of `item_value` in `loan.services.js` |
| **Insurance Calc** | Hardcoded 5%/week of `item_value` in `loan.services.js` |
| **Per-Day Charge** | **Does not exist** |
| **Rates** | Hardcoded constants (`DEPOSIT_RATE=0.2`, `INSURANCE_RATE=0.05`) |

---

## Target Design

### New Item Fields (set by lister at creation)
```sql
-- Items table additions
deposit_amount        DECIMAL(10,2) NOT NULL DEFAULT 0  -- Fixed deposit amount
per_day_charge        DECIMAL(10,2) NOT NULL DEFAULT 0  -- Rental charge per calendar day
insurance_amount      DECIMAL(10,2) NOT NULL DEFAULT 0  -- Fixed insurance per loan (or per day/week)
insurance_type        VARCHAR(20) DEFAULT 'per_loan'    -- 'per_loan' | 'per_day' | 'per_week'
```

### Loan Charges (calculated at approval)
```sql
-- Loans table (existing columns reused)
deposit_amount        = item.deposit_amount (copied at loan creation)
per_day_charge        = item.per_day_charge (copied at loan creation)
rental_days           = calculated from request dates
rental_total          = per_day_charge * rental_days
insurance_amount      = calculated based on item.insurance_type + duration
total_due             = deposit_amount + rental_total + insurance_amount
```

### Borrow Request Flow
1. **Borrower creates request** → sees estimated charges based on item's pricing + requested dates
2. **Lender approves** → system calculates exact charges, creates loan with those amounts
3. **Borrower pays** → deposit + rental_total + insurance before handover

---

## Implementation Plan

### Phase 1: Database Migration

**File**: `backend/migrations/add_lister_pricing.sql`

```sql
-- 1. Add pricing columns to items
ALTER TABLE items ADD COLUMN IF NOT EXISTS deposit_amount     DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN IF NOT EXISTS per_day_charge     DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN IF NOT EXISTS insurance_amount   DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN IF NOT EXISTS insurance_type     VARCHAR(20) NOT NULL DEFAULT 'per_loan';

-- Constraints
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'items_deposit_amount_check') THEN
        ALTER TABLE items ADD CONSTRAINT items_deposit_amount_check CHECK (deposit_amount >= 0);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'items_per_day_charge_check') THEN
        ALTER TABLE items ADD CONSTRAINT items_per_day_charge_check CHECK (per_day_charge >= 0);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'items_insurance_amount_check') THEN
        ALTER TABLE items ADD CONSTRAINT items_insurance_amount_check CHECK (insurance_amount >= 0);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'items_insurance_type_check') THEN
        ALTER TABLE items ADD CONSTRAINT items_insurance_type_check CHECK (insurance_type IN ('per_loan', 'per_day', 'per_week'));
    END IF;
END $$;

-- 2. Add rental tracking to loans
ALTER TABLE loans ADD COLUMN IF NOT EXISTS per_day_charge     DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_days        INTEGER NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_total       DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_paid        BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_paid_at     TIMESTAMPTZ;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_method      VARCHAR(20);
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_reference   VARCHAR(120);

-- Constraints
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'loans_per_day_charge_check') THEN
        ALTER TABLE loans ADD CONSTRAINT loans_per_day_charge_check CHECK (per_day_charge >= 0);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'loans_rental_days_check') THEN
        ALTER TABLE loans ADD CONSTRAINT loans_rental_days_check CHECK (rental_days >= 0);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'loans_rental_total_check') THEN
        ALTER TABLE loans ADD CONSTRAINT loans_rental_total_check CHECK (rental_total >= 0);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'loans_rental_method_check') THEN
        ALTER TABLE loans ADD CONSTRAINT loans_rental_method_check CHECK (rental_method IS NULL OR rental_method IN ('wallet', 'card', 'bank'));
    END IF;
END $$;

-- 3. Add rental payment indexes
CREATE INDEX IF NOT EXISTS idx_loans_rental_state ON loans(rental_paid);
```

### Phase 2: Backend Models

#### `items.model.js`
- Add new fields to `ITEM_SELECT`
- Update `create()` to accept new pricing fields
- Update `UPDATABLE` array

#### `loan.models.js`
- Add new fields to `LOAN_SELECT`
- Update `createFromRequest()` to copy pricing from item
- Add `markRentalPaid()` function

### Phase 3: Services

#### `loan.services.js` - **Major Rewrite**
Replace `calculateDepositAndInsurance()` with:

```javascript
const calculateLoanCharges = (item, startDate, endDate) => {
  const days = durationDays(startDate, endDate); // inclusive
  
  // Deposit: fixed amount from item
  const depositAmount = round2(item.deposit_amount || 0);
  
  // Rental: per_day_charge * days
  const perDayCharge = round2(item.per_day_charge || 0);
  const rentalTotal = round2(perDayCharge * days);
  
  // Insurance: based on item.insurance_type
  let insuranceAmount = 0;
  const insuranceBase = round2(item.insurance_amount || 0);
  switch (item.insurance_type) {
    case 'per_day':
      insuranceAmount = round2(insuranceBase * days);
      break;
    case 'per_week':
      const weeks = Math.max(1, Math.ceil(days / 7));
      insuranceAmount = round2(insuranceBase * weeks);
      break;
    case 'per_loan':
    default:
      insuranceAmount = insuranceBase;
      break;
  }
  
  return {
    item_value: round2(item.item_value || 0),          // kept for reference
    deposit_amount: depositAmount,
    per_day_charge: perDayCharge,
    rental_days: days,
    rental_total: rentalTotal,
    insurance_amount: insuranceAmount,
    insurance_type: item.insurance_type,
    total_amount: round2(depositAmount + rentalTotal + insuranceAmount),
  };
};
```

#### `borrowRequest.services.js`
- `approveRequest()`: Calculate charges using new function, include in approval response
- `createRequest()`: Optionally return estimated charges for borrower preview

### Phase 4: Controllers & Routes

#### `loan.controllers.js`
- `payRental(loanId, user, body)` - borrower pays rental_total
- Update `getCharges()` to include rental fields
- Update `createLoan` response to include rental breakdown

#### `loan.routes.js`
- Add `POST /api/loans/:id/rental` - pay rental charge
- Update `GET /api/loans/:id/charges` response

### Phase 5: Frontend (Flutter)

#### Models
- `item_model.dart`: Add `depositAmount`, `perDayCharge`, `insuranceAmount`, `insuranceType`
- `loan_model.dart`: Add `perDayCharge`, `rentalDays`, `rentalTotal`, `rentalPaid`, `rentalPaidAt`, `rentalMethod`

#### Screens
- **`add_item_screen.dart`**: Add pricing fields (deposit, per-day, insurance amount + type dropdown)
- **`item_details_screen.dart`**: Show pricing breakdown
- **`make_request_screen.dart`**: Show estimated charges based on dates
- **`requests_screen.dart`** (lender view): Show charges when approving
- **`handover_screen.dart`**: Show rental payment status
- **New**: `rental_payment_screen.dart` - pay rental charge

#### ViewModels
- `item_viewmodel.dart`: Pass pricing fields to API
- `loan_viewmodel.dart`: Add `payRental()`, `getCharges()`

---

## API Response Examples

### Item Creation Request
```json
POST /api/items
{
  "title": "Camera",
  "item_value": 1000,
  "deposit_amount": 200,
  "per_day_charge": 50,
  "insurance_amount": 100,
  "insurance_type": "per_loan"
}
```

### Borrow Request Approval Response
```json
{
  "success": true,
  "request": { ... },
  "charges": {
    "deposit_amount": 200,
    "per_day_charge": 50,
    "rental_days": 7,
    "rental_total": 350,
    "insurance_amount": 100,
    "insurance_type": "per_loan",
    "total_amount": 650,
    "amount_due": 650
  }
}
```

### Loan Charges Response
```json
GET /api/loans/:id/charges
{
  "success": true,
  "charges": {
    "loan_id": 123,
    "stage": "awaiting_handover",
    "deposit_amount": 200,
    "deposit_paid": true,
    "per_day_charge": 50,
    "rental_days": 7,
    "rental_total": 350,
    "rental_paid": false,
    "insurance_amount": 100,
    "insurance_paid": true,
    "total_amount": 650,
    "amount_due": 350
  }
}
```

---

## Validation Checklist

### Database
- [ ] Migration runs without errors
- [ ] New columns exist with correct defaults/constraints
- [ ] Existing items get default values (0)

### Backend
- [ ] Item creation accepts all 4 pricing fields
- [ ] Item listing returns pricing fields
- [ ] Borrow request approval calculates charges correctly
- [ ] Loan creation copies pricing from item
- [ ] Rental payment endpoint works
- [ ] Charges endpoint returns all fields

### Frontend
- [ ] Add item screen has all pricing inputs
- [ ] Item details shows pricing
- [ ] Borrow request shows estimate
- [ ] Approval screen shows breakdown
- [ ] Rental payment screen works
- [ ] Handover shows rental status

### Edge Cases
- [ ] Zero pricing (free items)
- [ ] Insurance per_day/per_week calculations
- [ ] Date changes after approval (should not affect locked-in charges)
- [ ] Partial payments (deposit paid, rental pending)

---

## Migration Strategy

1. **Deploy migration** - adds columns with defaults
2. **Deploy backend** - handles new fields (backward compatible)
3. **Deploy frontend** - uses new fields
4. **Optional**: Backfill existing items with default pricing

---

## Out of Scope
- Dynamic pricing (surge, discounts)
- Lister editing pricing after loans exist
- Rental refunds on early return
- Pro-rated daily charges
- Payment gateway integration (mocked)