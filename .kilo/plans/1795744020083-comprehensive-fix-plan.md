# BorrowCircle - Comprehensive Fix Plan

## Issues Summary

| Issue | Status | Root Cause |
|-------|--------|------------|
| **Deposit/Insurance System** | Backend ✅, Flutter ❌ | Frontend UI completely missing |
| **Admin Reply to Support Chats** | Backend ✅, Admin FE ❌ | Read-only UI, missing reply input |
| **Dark Theme (Flutter)** | Partial | Uses `ColorScheme.fromSeed` instead of custom palette |
| **Dark Theme (Admin)** | ❌ | No dark mode CSS variables/media queries |
| **Admin Delete Users/Items** | Backend ✅, FE has modals | Error display may need improvement |
| **Admin Nav Buttons Too High** | Needs fix | Missing safe-area handling |

---

## 1. Deposit & Insurance System (Flutter Frontend)

### Backend Status: ✅ Complete
- Migration: `migrations/add_loan_deposit_insurance.sql`
- Services: `loan.services.js` - `calculateDepositAndInsurance`, `payDeposit`, `payInsurance`, `refundDeposit`, `quoteRequest`, `getCharges`
- Controllers: `loan.controllers.js` - all endpoints exposed
- Routes: `loan.routes.js` - `/charges`, `/deposit`, `/insurance`, `/refund-deposit`

### Flutter Frontend: ❌ Missing Entirely

#### Files to Create/Modify:

| File | Action | Description |
|------|--------|-------------|
| `frontend/lib/data/models/loan_model.dart` | **Modify** | Add deposit/insurance fields to model |
| `frontend/lib/data/services/loan_service.dart` | **Create** | New service for deposit/insurance API calls |
| `frontend/lib/data/repositories/loan_repository_impl.dart` | **Modify** | Add deposit/insurance methods |
| `frontend/lib/presentation/viewmodels/loan_viewmodel.dart` | **Modify** | Add deposit/insurance payment logic |
| `frontend/lib/presentation/screens/deposit_insurance_screen.dart` | **Create** | NEW: Payment screen showing breakdown & payment options |
| `frontend/lib/presentation/screens/handover_screen.dart` | **Modify** | Show deposit/insurance status warnings |
| `frontend/lib/presentation/screens/return_item_screen.dart` | **Modify** | Show deposit refund status |
| `frontend/lib/presentation/widgets/app_widgets.dart` | **Modify** | Add payment method selector widget |

#### Loan Model Fields to Add:
```dart
final double depositAmount;
final double insuranceAmount;
final bool depositPaid;
final bool insurancePaid;
final bool depositRefunded;
final String? depositMethod;
final String? insuranceMethod;
final String? depositReference;
final String? insuranceReference;
final DateTime? depositPaidAt;
final DateTime? insurancePaidAt;
final DateTime? depositRefundedAt;
```

#### DepositInsuranceScreen UI:
- Show item value, loan duration
- Breakdown: Deposit (20% of value), Insurance (5%/week × weeks)
- Total amount due
- Payment methods: Wallet / Card / Bank Transfer
- "Pay Deposit" button → calls `payDeposit`
- "Pay Insurance" button (disabled until deposit paid) → calls `payInsurance`
- Shows current payment status

---

## 2. Admin Reply to Support Chats

### Backend Status: ✅ Complete
- Route: `POST /api/admin/support-chats/:id/messages` → `admin.controllers.sendSupportMessage`
- Service: `admin.services.sendSupportMessage` - uses `Chat.createMessage`
- Validates: support conversation, non-empty text, max 5000 chars

### Admin Frontend: ❌ Read-Only UI

#### Files to Modify:
| File | Action |
|------|--------|
| `admin/src/pages/SupportChats/SupportChatDetail.jsx` | **Modify** - Add reply input field + send button |
| `admin/src/api/chats.js` | **Modify** - Add `sendSupportMessage` function |

#### SupportChatDetail Changes:
```jsx
// Add at bottom of chat thread
<div className={styles["chat-input"]}>
  <Input
    value={replyText}
    onChange={(e) => setReplyText(e.target.value)}
    placeholder="Type your reply..."
    onKeyDown={(e) => e.key === 'Enter' && !e.shiftKey && sendReply()}
  />
  <Button onClick={sendReply} disabled={!replyText.trim() || sending}>
    Send
  </Button>
</div>

// Add sendReply function
const sendReply = async () => {
  setSending(true);
  try {
    await sendSupportMessage(id, { text: replyText });
    setReplyText('');
    reload(); // refresh messages
  } catch (err) {
    setError(err.message);
  } finally {
    setSending(false);
  }
};
```

---

## 3. Dark Theme Fixes

### 3A. Flutter Dark Theme

**Current Problem:** Uses `ColorScheme.fromSeed` which generates colors automatically instead of using BorrowCircle's custom dark palette.

**Files to Modify:**
| File | Action |
|------|--------|
| `frontend/lib/presentation/theme/app_theme.dart` | **Modify** - Replace `ColorScheme.fromSeed` with manual ColorScheme using custom dark colors |

**Required ColorScheme for Dark:**
```dart
colorScheme: ColorScheme(
  brightness: Brightness.dark,
  primary: AppColors.primary,           // #0F766E
  onPrimary: Colors.white,
  primaryContainer: AppColors.primaryLightActive,  // #B5D5D2
  onPrimaryContainer: AppColors.textDark,
  secondary: AppColors.secondary,       // #10B981
  onSecondary: Colors.white,
  secondaryContainer: AppColors.secondaryLight,
  onSecondaryContainer: AppColors.textDark,
  tertiary: AppColors.tertiary,         // #F59E0B
  onTertiary: Colors.white,
  tertiaryContainer: AppColors.tertiaryLight,
  onTertiaryContainer: AppColors.textDark,
  error: AppColors.error,
  onError: Colors.white,
  errorContainer: AppColors.errorLight,
  onErrorContainer: AppColors.textDark,
  surface: AppColors.surfaceDark,       // #122420
  onSurface: AppColors.textLight,       // white
  surfaceContainerHighest: AppColors.borderDark,
  outline: AppColors.borderDark,        // #243E38
  outlineVariant: AppColors.borderDark,
  shadow: Colors.black,
  scrim: Colors.black,
  inverseSurface: AppColors.background,
  onInverseSurface: AppColors.textDark,
  inversePrimary: AppColors.primary,
),
```

### 3B. Admin Dark Theme

**Current Problem:** No dark mode support at all in CSS.

**Files to Modify:**
| File | Action |
|------|--------|
| `admin/src/styles/variables.css` | **Modify** - Add dark mode CSS variables + `@media (prefers-color-scheme: dark)` |
| `admin/src/styles/globals.css` | **Modify** - Ensure all colors use CSS variables |

**Dark Mode Variables to Add:**
```css
@media (prefers-color-scheme: dark) {
  :root {
    --color-background: #0b1916;
    --color-surface: #122420;
    --color-border: #243e38;
    --color-text-dark: #ffffff;
    --color-text-grey: #9cb4ae;
    --color-primary-light: #0a3d39;
    --color-primary-light-active: #1a5c56;
    --color-secondary-light: #064e3b;
    --color-tertiary-light: #78350f;
    --color-error-light: #7f1d1d;
    --color-success-light: #064e3b;
    --color-warning-light: #78350f;
  }
}
```

---

## 4. Admin Delete Users/Items - Error Display

### Current State: Backend ✅, Frontend has modals but may need better error display

**Backend Errors (Clear & Correct):**
- User: "Cannot delete a user with loan history (loans and reviews would be lost)" - 409
- Item: "Cannot delete an item with loan history (loans and reviews would be lost)" - 409

**Frontend Check:**
- `UserDetail.jsx` - Has delete modal, shows `errorMessage(err)` in feedback alert
- `ItemDetail.jsx` - Has delete modal, shows `errorMessage(err)` in feedback alert

**Potential Fix:** Ensure error messages from backend are properly displayed. The `errorMessage` utility in `admin/src/api/axios.js` should extract the message correctly.

---

## 5. Admin Navigation Safe Area (Buttons Too High)

### Problem: Navigation buttons overlap status bar/time on mobile

**Files to Modify:**
| File | Action |
|------|--------|
| `admin/src/components/layout/AdminLayout.jsx` | **Modify** - Add safe-area padding to main content |
| `admin/src/components/ui/Sidebar.jsx` | **Modify** - Add `padding-top: env(safe-area-inset-top)` |
| `admin/src/components/ui/Header.jsx` | **Modify** - Add `padding-top: env(safe-area-inset-top)` |
| `admin/src/styles/variables.css` | **Modify** - Add safe-area CSS variables |

**CSS Fix:**
```css
/* In variables.css */
:root {
  --safe-top: env(safe-area-inset-top, 0);
  --safe-bottom: env(safe-area-inset-bottom, 0);
  --safe-left: env(safe-area-inset-left, 0);
  --safe-right: env(safe-area-inset-right, 0);
}

/* In layout.module.css */
.sidebar {
  padding-top: var(--safe-top);
}
.header {
  padding-top: var(--safe-top);
}
.main-content {
  padding-top: var(--safe-top);
}
```

---

## Implementation Order

### Phase 1: Critical User-Facing Features
1. **Flutter Deposit/Insurance UI** - Complete missing frontend for existing backend
2. **Admin Reply to Support Chats** - Enable admin to respond to users

### Phase 2: Theme & UX Polish
3. **Flutter Dark Theme** - Fix color scheme to use custom palette
4. **Admin Dark Theme** - Add complete dark mode support
5. **Admin Safe Area** - Fix navigation button positioning

### Phase 3: Error Handling Polish
6. **Admin Delete Error Display** - Verify/improve error message visibility

---

## Validation Checklist

### Deposit/Insurance
- [ ] Borrower sees deposit/insurance breakdown after request approval
- [ ] Can pay deposit via Wallet/Card/Bank
- [ ] Insurance payment only enabled after deposit paid
- [ ] Handover screen shows payment status warnings
- [ ] Return screen shows deposit refund status
- [ ] Owner can refund deposit after return

### Admin Reply
- [ ] Admin sees reply input at bottom of support chat
- [ ] Sent messages appear in real-time (polling)
- [ ] Messages show "Admin" sender label
- [ ] Character limit enforced (5000)

### Dark Theme (Flutter)
- [ ] AppBar uses surfaceDark background
- [ ] Input fields use surfaceDark fill, borderDark borders
- [ ] Cards use surfaceDark background
- [ ] Text uses textLight/textMutedDark appropriately
- [ ] Navigation bar uses surfaceDark
- [ ] Snackbars readable in dark mode

### Dark Theme (Admin)
- [ ] Background switches to #0b1916
- [ ] Sidebar uses surfaceDark
- [ ] Cards use surfaceDark
- [ ] Text is readable (white/light grey)
- [ ] Borders use borderDark
- [ ] Inputs use surfaceDark fill
- [ ] Tables readable
- [ ] Modals readable

### Safe Area
- [ ] Sidebar doesn't overlap status bar on iOS/Android
- [ ] Header doesn't overlap status bar
- [ ] Content not cut off by home indicator
- [ ] Works on notched devices

---

## Out of Scope
- Real-time WebSocket chat (currently polling)
- Payment gateway integration (mocked)
- Partial deposit refunds for damages
- Insurance claims workflow
- Multi-admin chat assignment