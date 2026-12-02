# Implementation Summary — Deposit/Insurance, Chat Fixes, QR Scanner

Everything in the plan is implemented, verified, and passing: **76 backend tests
+ 35 Flutter tests + admin build/lint**.

---

## 1. Deposit & Early Insurance System

### Backend (all new files exist, all endpoints tested)

| File | What changed |
|------|-------------|
| `backend/migrations/add_loan_deposit_insurance.sql` | **NEW** — adds `items.item_value` and 10 `loans` columns (deposit/insurance amounts, paid/refunded flags, timestamps, methods, references) with check constraints. **Applied to the live database.** Idempotent. |
| `backend/src/models/loan.models.js` | Money columns added to `LOAN_SELECT` (cast to `float8` so they arrive as JS numbers), `findRequestForCharges`, `createFromRequest` now stores the charges, plus `setCharges`, `markDepositPaid`, `markInsurancePaid`, `markDepositRefunded`. `markReturned` releases the deposit **in the same transaction** as the return. |
| `backend/src/services/loan.services.js` | **NEW logic**: `calculateDepositAndInsurance` (deposit = 20% of value, insurance = 5%/week rounded up to whole weeks), `quoteRequest`, `getCharges`, `payDeposit`, `payInsurance`, `refundDeposit`, `presentCharges`. `createLoan` works out the charges when the loan is born; `returnLoan` and `handoverLoan` return the money state. |
| `backend/src/controllers/loan.controllers.js` + `routes` | `GET /loans/:id/charges`, `POST /loans/:id/deposit`, `POST /loans/:id/insurance`, `POST /loans/:id/refund-deposit` |
| `backend/src/routes/borrowRequests.routes.js` + controller/service | `GET /requests/:id/charges` — the borrower sees the numbers **before** a loan exists |
| `backend/src/services/borrowRequest.services.js` | `approveRequest` returns `charges` in its response |
| `backend/src/services/item.services.js` + `models/items.model.js` | owners can set `item_value` (validated, capped) which drives the whole calculation |

### Flutter frontend (was completely missing — now built)

| File | What changed |
|------|-------------|
| `data/models/loan_model.dart` | 14 new fields + `hasCharges`, `chargesSettled`, `amountDue` helpers; tolerant money parsing (number **or** numeric string) |
| `data/models/loan_charges_model.dart` | **NEW** — the quote model with `canPayDeposit` / `canPayInsurance` / `refundPending` |
| `data/repositories/loan_repository.dart` + `_impl.dart` | `getCharges`, `quoteRequest`, `payDeposit`, `payInsurance`, `refundDeposit` |
| `presentation/viewmodels/loan_viewmodel.dart` | payment methods driving those calls |
| `presentation/screens/deposit_insurance_screen.dart` | **NEW** — breakdown (item value → 20% deposit → 5%/week insurance → total → outstanding), live payment state, method picker, confirm-before-pay, "Pay deposit" unlocks "Pay insurance" |
| `presentation/screens/handover_screen.dart` | deposit/insurance card with a **Pay now** shortcut and the "ask the borrower to settle it" note for the owner |
| `presentation/screens/return_item_screen.dart` | pre-return money summary and, after the return, "Refunded: Rs X" / "Refund pending" plus a **Refund the deposit** action |
| `presentation/screens/requests_screen.dart` | the charges sheet after an approval, and a charges preview before the owner starts the loan |
| `presentation/screens/loans_screen.dart` | a one-line money chip on every loan card |
| `presentation/widgets/app_widgets.dart` | `PaymentMethodSelector` (wallet/card/bank, using the non-deprecated `RadioGroup`) and `MoneyRow` |
| `presentation/utils/format.dart` | `Fmt.money` / `Fmt.moneyShort` |

### Admin dashboard
`LoansList` gained Deposit and Insurance columns; `LoanDetail` gained a full
"Deposit & insurance" card. `admin/src/utils/format.js` gained `formatMoney`.

---

## 2. Chat System Fixes

### Lender can reach the loan chat
Already present on the loan cards and proved to work for **both** sides
(`POST /api/chats/loan/:id` returns the same thread for the owner and the
borrower — verified in the E2E suite, "the chat returns the same thread for
both sides").

### Admin can reply to support chats
| File | What changed |
|------|-------------|
| `backend/src/services/admin.services.js` | **NEW** `sendSupportMessage` (support threads only, non-empty, 5000-char cap) |
| `backend/src/controllers/admin.controllers.js` + `routes/admin.routes.js` | `POST /api/admin/support-chats/:id/messages` (admin-only) |
| `admin/src/api/chats.js` | `sendSupportMessage` |
| `admin/src/pages/SupportChats/SupportChatDetail.jsx` | reply textarea + Send button, Enter-to-send, character counter, inline error alert, optimistic clear + reload |
| `admin/src/components/ui/Input.jsx` | `multiline` support renders a `<textarea>` |
| `admin/src/pages/pages.module.css` | `.chat-composer` styles |

---

## 3. Safe Area (buttons no longer sit under the status bar)
`admin/src/styles/variables.css` defines `--safe-top/-bottom/-left/-right` from
`env(safe-area-inset-*)` (0 where unsupported, so it is safe everywhere).
`layout.module.css` applies them to the sidebar, the header (padding-top) and
the main content (padding-bottom for the home indicator), including the mobile
drawer `inset`. `Sidebar.jsx` and `Header.jsx` set the same insets inline.

## 4. Dark Theme
* **Flutter** — `app_theme.dart` now spells out `ColorScheme` for light and
  dark instead of `ColorScheme.from_seed` (which was overriding the brand
  palette). `AppCard`, `SegmentedTabs`, `PillTag`, `InfoBanner`, `ScreenHeader`,
  `NetImage`, `MessageBubble` and `ChatInputField` read from the scheme, and the
  bottom sheets no longer force white.
* **Admin** — a `prefers-color-scheme: dark` block (plus a `[data-theme]`
  escape hatch) flips every palette token. Rail/button/sidebar tokens keep high
  contrast (dark teal with white text) while ordinary text goes bright teal.

## 5. Delete Users/Items error display
`errorMessage` already extracted `error.response.data.message`, which matches
the backend's `{success:false,message}` shape. The real gap was that the modal
closed on failure — it now **stays open with the server's reason inside it**
("Cannot delete a user with loan history…") on both `UserDetail` and `ItemDetail`.

## 6. QR Scanner hardening
`qr_scanner_screen.dart` was rebuilt around real failure modes:
- camera permission requested on the way in, with a distinct state for
  "permanently denied" (Open settings / Try again / enter the code by hand);
- a start-failure state with a retry;
- a scan-frame overlay and a loading placeholder so the screen is never a black
  rectangle;
- flash toggle; `autoStart: false` so it only starts after permission;
- `permission_handler` added to `pubspec.yaml`.

---

## Test results (all green)

| Suite | Tests | Result |
|-------|-------|--------|
| `backend/tests/deposit_insurance.test.js` | 28 | ✅ pass |
| `backend/tests/users_and_admins.test.js` | 11 | ✅ pass |
| `backend/tests/api_e2e.test.js` (real Express server + cookies) | 37 | ✅ pass |
| **Backend total** (`npm test`) | **76** | **✅ 76 pass / 0 fail** |
| `frontend/test/deposit_insurance_test.dart` | 14 | ✅ pass |
| **Flutter total** (`flutter test`) | **35** | **✅ all passed** |
| `flutter analyze lib` | — | ✅ 0 errors, 0 warnings |
| `admin` build (`vite build`) | — | ✅ 130 modules transformed |
| `admin` lint (`oxlint src`) | — | ✅ 1 pre-existing warning in `useApi.js`, untouched |

The E2E suite covers the whole journey over HTTP: login → list item → request →
preview charges → approve (charges returned) → create loan (charges stored) →
lender is refused the deposit → bad method rejected → deposit paid → double
payment rejected → insurance blocked until the deposit → insurance paid →
lender opens the chat → both sides post → return **refunds the deposit** →
double refund rejected → admin-only refund path → admin replies to the support
chat (borrower sees it) → admin-only + empty-reply + private-chat guards →
admin dashboard reads.

### New users & admins — verified
`users_and_admins.test.js` proves: a **new user registers** (role always
`user`, never taken from the body), gets both tokens, appears in the admin user
list, can log in; an **admin promotes them**, the new token says `admin`, they
appear in the admin list, self-role-change and bad roles are refused, and the
account can be deleted when it has no loan history.