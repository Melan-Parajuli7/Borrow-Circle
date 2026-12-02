# Pricing System Implementation Plan

## Goal
Enable listers to set deposit, per-day rental charge, and insurance when creating/editing an item. These values are stored on the item and copied to the loan at approval for automatic total cost calculation based on borrow duration.

## Backend Status (✅ Complete)
All pricing fields already exist and are wired end-to-end:
- **Model** (`items.model.js`): `item_value`, `deposit_amount`, `per_day_charge`, `insurance_amount`, `insurance_type` in CREATE, UPDATE, SELECT
- **Service** (`item.services.js`): `parsePricing()` validates all four fields; spread into create/update
- **Controller** (`item.controllers.js`): Passes `req.body` through to service
- **Routes** (`item.routes.js`): `POST /api/items`, `PUT /api/items/:id` accept multipart with these fields

## Frontend Changes Required

### 1. ItemModel (`frontend/lib/data/models/item_model.dart`)
Add pricing fields to model, fromJson, toJson, copyWith:
```dart
final double itemValue;
final double depositAmount;
final double perDayCharge;
final double insuranceAmount;
final String insuranceType; // 'per_loan' | 'per_day' | 'per_week'
```

### 2. ItemRepository (`frontend/lib/data/repositories/item_repository_impl.dart`)
Update `_fields()` helper and `createItem`/`updateItem` to include pricing fields in multipart request.

### 3. ItemViewModel (`frontend/lib/presentation/viewmodels/item_viewmodel.dart`)
Add pricing parameters to `createItem` and `updateItem` methods; pass through to repository.

### 4. AddItemScreen (`frontend/lib/presentation/screens/add_item_screen.dart`)
Add pricing section with form fields:
- **Item Value** (required, number) — drives legacy deposit/insurance fallbacks
- **Deposit Amount** (optional, number, default 0)
- **Per-Day Rental Charge** (optional, number, default 0)
- **Insurance Amount** (optional, number, default 0)
- **Insurance Type** (dropdown: per_loan, per_day, per_week, default per_loan)

Use `TextEditingController` for each numeric field with `TextInputType.number`. Add validators for non-negative numbers.

### 5. Loan Calculation Integration (Future/Backend)
At loan approval (`loan.services.js` → `calculateDepositAndInsurance`):
- Read `item.per_day_charge`, `item.deposit_amount`, `item.insurance_amount`, `item.insurance_type`
- Calculate rental total = `per_day_charge * number_of_days`
- Calculate insurance per `insurance_type` (per_loan: flat, per_day: * days, per_week: * weeks)
- Total due = deposit + rental_total + insurance
- Store snapshot on loan record

## Validation Rules
- All amounts ≥ 0
- Item Value ≤ 9,999,999.99 (backend limit)
- Insurance Type ∈ {per_loan, per_day, per_week}
- Deposit, Per-Day, Insurance optional (default 0 / per_loan)

## Edge Cases
- Editing item with active loan: pricing changes should NOT affect existing loan (backend already copies values at loan creation)
- Group items: same pricing fields apply
- Missing fields default to 0 / 'per_loan' (backend behavior)

## Testing Checklist
1. Create item with all pricing fields → verify API request includes them
2. Edit item → verify pricing fields pre-populate and update
3. List item → verify pricing fields returned in feed/item detail
4. Loan approval → verify total calculation uses item pricing snapshot