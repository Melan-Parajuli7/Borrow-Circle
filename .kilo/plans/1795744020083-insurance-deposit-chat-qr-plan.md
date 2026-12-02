# BorrowCircle - Insurance/Deposit, Chat Fixes & QR Scanner Implementation Plan

## Overview
This plan addresses three major areas:
1. **Insurance & Early Deposit System** - Add deposit and insurance when borrower requests an item
2. **Chat System Fixes** - Lender access to loan chats, Admin reply to support chats, Navigation button positioning
3. **QR Code Scanner** - Verify/fix the camera scanner for handover

---

## Current State Analysis

### Loan Flow (Current)
```
Borrow Request → Approved → Loan Created (awaiting_handover) → Handover (code/QR) → On Loan → Return → Review
```

### Chat System (Current)
- **Loan chats**: Created via `POST /api/chats/loan/:loanId` - between borrower & owner
- **Admin support chats**: Created via `POST /api/chats/admin` - between user & admin
- **Admin dashboard**: Can view support chats but **read-only** (no reply)
- **Lender access**: No explicit UI entry point for lenders to access loan chats

### QR Scanner
- `QrScannerScreen` exists using `mobile_scanner` package
- Integrated in `HandoverScreen._ownerCodeEntry()` via "Scan QR code" button
- Borrower sees QR code in `_borrowerCode()`

---

## 1. Insurance & Early Deposit System

### Backend Changes

#### Database Migration
```sql
-- Add to loans table
ALTER TABLE loans ADD COLUMN deposit_amount DECIMAL(10,2) DEFAULT 0;
ALTER TABLE loans ADD COLUMN insurance_amount DECIMAL(10,2) DEFAULT 0;
ALTER TABLE loans ADD COLUMN deposit_paid BOOLEAN DEFAULT FALSE;
ALTER TABLE loans ADD COLUMN insurance_paid BOOLEAN DEFAULT FALSE;
ALTER TABLE loans ADD COLUMN deposit_refunded BOOLEAN DEFAULT FALSE;
```

#### Loan Model Updates (`loan.models.js`)
- Add `deposit_amount`, `insurance_amount`, `deposit_paid`, `insurance_paid`, `deposit_refunded` to SELECT
- Update `createFromRequest` to accept and store deposit/insurance amounts

#### Loan Services (`loan.services.js`)
- **New**: `calculateDepositAndInsurance(itemValue, loanDuration)` - business logic
  - Deposit: 20% of item value (configurable)
  - Insurance: 5% of item value per week (configurable)
- **Modify**: `createFromRequest` - accept deposit/insurance params
- **New**: `processDepositPayment(loanId, paymentIntentId)` - mark deposit as paid
- **New**: `processInsurancePayment(loanId, paymentIntentId)` - mark insurance as paid
- **Modify**: `markReturned` - handle deposit refund logic

#### Loan Controllers (`loan.controllers.js`)
- **Modify**: `createLoan` - accept deposit/insurance, return payment info
- **New**: `payDeposit` - POST `/api/loans/:id/deposit`
- **New**: `payInsurance` - POST `/api/loans/:id/insurance`
- **New**: `refundDeposit` - POST `/api/loans/:id/refund-deposit` (admin or auto on return)

#### Request Services (`borrowRequest.services.js`)
- **Modify**: `approveRequest` - calculate and return deposit/insurance amounts before loan creation

### Frontend Changes (Flutter)

#### Loan Model (`loan_model.dart`)
```dart
final double depositAmount;
final double insuranceAmount;
final bool depositPaid;
final bool insurancePaid;
final bool depositRefunded;
```

#### Loan ViewModel (`loan_viewmodel.dart`)
- Add `createLoanWithPayment(requestId)` - handles deposit/insurance payment flow
- Add `payDeposit(loanId)`, `payInsurance(loanId)`, `refundDeposit(loanId)`

#### Screens
1. **New**: `deposit_insurance_screen.dart` - Shows deposit/insurance amounts, payment options
   - Shows breakdown: Item value, Deposit (20%), Insurance (5%/week × duration)
   - Payment methods: Wallet, Card, Bank transfer
   - "Pay Now" button for each

2. **Modify**: `handover_screen.dart` - Show deposit/insurance status
   - If deposit not paid, show warning before handover
   - If insurance not paid, show warning

3. **Modify**: `return_item_screen.dart` - Show deposit refund status
   - After return, show "Deposit refunded: $X" or "Refund pending"

#### Repository
- Add deposit/insurance endpoints to `LoanRepositoryImpl`

---

## 2. Chat System Fixes

### Issue A: Lender Can't See/Access Loan Chats

#### Root Cause
Lenders (owners) don't have a clear entry point to access loan chats from their loan list.

#### Solution: Add "Message" button to Lender's Loan Cards

**Files to Modify:**
1. `frontend/lib/presentation/screens/loans_screen.dart` - Add "Message" button to lending loan cards
2. `frontend/lib/presentation/widgets/loan_card.dart` - Add onTap for message action
3. Ensure `ConversationViewModel.startLoanConversation(loanId)` works for both borrower AND lender

**Backend**: Already supports this - `startLoanConversation` checks if user is borrower OR owner (line 213-216 in chat.services.js)

### Issue B: Admin Can't Reply to Support Chats

#### Root Cause
Admin dashboard `SupportChatDetail` is read-only (comment on line 14-15). No POST endpoint for admin to send messages to support chats.

#### Solution: Add Admin Reply Feature

**Backend Changes:**
1. **Modify** `chat.services.js` - `sendMessage` already works for admins (line 77-82 in loadConversation allows admin access)
2. **Modify** `admin.controllers.js` - Add `sendSupportMessage` endpoint
3. **Add** route: `POST /api/admin/support-chats/:id/messages` in `admin.routes.js`

**Frontend Changes (React Admin):**
1. **Modify** `admin/src/pages/SupportChats/SupportChatDetail.jsx`:
   - Add message input field at bottom
   - Add "Send" button
   - Call new API endpoint
   - Optimistic UI update

2. **Modify** `admin/src/api/chats.js`:
   - Add `sendSupportMessage(id, text)` function

3. **Backend**: The existing `ChatService.sendMessage` in chat.services.js already allows admins to send messages (loadConversation allows admin role). Just need to expose it via admin routes.

### Issue C: Navigation Buttons Too High (Admin Dashboard)

#### Root Cause
The sidebar/header layout on mobile has navigation elements positioned too close to the top (status bar/time area).

#### Solution: Adjust CSS for Safe Area Insets

**Files to Modify:**
1. `admin/src/components/layout/layout.module.css`:
   - Add `padding-top: env(safe-area-inset-top)` to `.sidebar` and `.header`
   - Adjust `.main-content` padding-top
   - Ensure header height accounts for safe area

2. `admin/src/components/ui/Sidebar.jsx`:
   - Add `style={{ paddingTop: 'env(safe-area-inset-top)' }}` to sidebar wrapper

3. `admin/src/components/ui/Header.jsx`:
   - Add `style={{ paddingTop: 'env(safe-area-inset-top)' }}` to header

---

## 3. QR Code Scanner Verification

### Current Implementation
- `QrScannerScreen` uses `mobile_scanner` package ✓
- Integrated in `HandoverScreen._ownerCodeEntry()` via IconButton ✓
- Borrower sees QR code via `QrImageView` ✓

### Issues to Verify/Fix
1. **Permission handling** - Ensure camera permission is requested
2. **Error handling** - Handle cases where scanner fails
3. **UI feedback** - Show scanning indicator
4. **Code validation** - Verify 6-digit code format after scan

### Files to Review/Modify:
1. `frontend/lib/presentation/screens/qr_scanner_screen.dart` - Add permission request, better error handling
2. `frontend/lib/presentation/screens/handover_screen.dart` - Verify `_scanQR` flow works end-to-end
3. `pubspec.yaml` - Ensure `mobile_scanner` and `permission_handler` dependencies

---

## Implementation Order

### Phase 1: Chat System Fixes (High Priority - User Facing)
1. ✅ Add "Message" button for lenders in loan list
2. ✅ Add Admin reply to support chats (backend + frontend)
3. ✅ Fix admin navigation safe area

### Phase 2: QR Scanner Verification
1. ✅ Verify camera permissions
2. ✅ Test end-to-end scan flow
3. ✅ Add proper error handling

### Phase 3: Insurance & Deposit System (Major Feature)
1. Database migration
2. Backend services & controllers
3. Frontend models & viewmodels
4. New screens (Deposit/Insurance payment)
5. Integration with loan flow

---

## API Endpoints Summary

### New/Modified Endpoints

| Endpoint | Method | Purpose | Access |
|----------|--------|---------|--------|
| `/api/loans` | POST | Create loan with deposit/insurance | Borrower |
| `/api/loans/:id/deposit` | POST | Pay deposit | Borrower |
| `/api/loans/:id/insurance` | POST | Pay insurance | Borrower |
| `/api/loans/:id/refund-deposit` | POST | Refund deposit | Owner/Admin |
| `/api/admin/support-chats/:id/messages` | POST | Admin reply to support chat | Admin |

---

## Validation Checklist

### Chat Fixes
- [ ] Lender can see "Message" button on active loans
- [ ] Lender tapping "Message" opens chat with borrower
- [ ] Admin can type and send reply in SupportChatDetail
- [ ] Admin reply appears in real-time (polling)
- [ ] Mobile admin dashboard has proper safe-area padding
- [ ] Navigation buttons don't overlap status bar

### QR Scanner
- [ ] Camera permission requested on first use
- [ ] Scanner opens and detects QR code
- [ ] Scanned code auto-fills in owner's input field
- [ ] Invalid QR codes show error message
- [ ] Works on both iOS and Android

### Insurance & Deposit
- [ ] Deposit/insurance calculated on request approval
- [ ] Borrower sees amounts before loan creation
- [ ] Payment flow completes successfully
- [ ] Loan shows deposit/insurance status
- [ ] Deposit refunded on successful return
- [ ] Insurance not refunded (consumed)
- [ ] Owner sees deposit status on return screen

---

## Dependencies

### Flutter (pubspec.yaml)
```yaml
dependencies:
  mobile_scanner: ^5.0.0
  permission_handler: ^11.0.0
  # Existing: provider, http, intl, qr_flutter
```

### React Admin (package.json)
```json
dependencies:
  react-router-dom: ^6.x
  axios: ^1.x
  date-fns: ^3.x
  # Existing UI components
```

### Backend (package.json)
No new dependencies needed - uses existing pg, express, etc.

---

## Risk Assessment

| Risk | Impact | Mitigation |
|------|--------|------------|
| Payment integration complexity | High | Use existing payment gateway, mock for MVP |
| Database migration on production | Medium | Test migration script, backup before deploy |
| Admin reply breaking existing chat | Low | Add new endpoint, don't modify existing |
| Safe-area CSS not working on all devices | Medium | Test on iOS/Android, use CSS env() |

---

## Out of Scope (Future)
- WebSocket real-time chat (currently polling)
- Partial deposit refunds for damages
- Insurance claims workflow
- Multi-admin support chat assignment
- Chat file/image sharing