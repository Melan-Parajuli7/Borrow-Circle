# Chat System Frontend Implementation Plan - BorrowCircle

## Overview
Implement the frontend screens for the chat system matching the BorrowCircle design system (teal primary #0F766E, consistent with Figma palette). The backend APIs are already complete.

---

## Current State Analysis

### Backend (Complete ✅)
| Endpoint | Purpose | Access |
|----------|---------|--------|
| `GET /api/chats/my` | User's conversation list | Protected (user) |
| `POST /api/chats/loan/:loanId` | Start lender-borrower chat | Protected (loan participant) |
| `POST /api/chats/admin` | Start admin support chat | Protected (user) |
| `GET /api/chats/:id/messages` | Paginated messages | Protected (participant) |
| `POST /api/chats/:id/messages` | Send message | Protected (participant) |
| `PATCH /api/chats/:id/read` | Mark as read | Protected (participant) |
| `GET /api/admin/support-chats` | Admin support chat list | Admin only |
| `GET /api/admin/support-chats/:id/messages` | Admin support chat messages | Admin only |

### Frontend (Partial)
| Screen | Status | Location |
|--------|--------|----------|
| ConversationListPage | ✅ Implemented | `conversation_list_screen.dart` |
| ChatPage | ✅ Implemented | `chat_page.dart` |
| ContactAdminScreen | ❌ Missing (referenced in profile) | Need to create |
| Admin Support Chat List | ❌ Missing (React admin dashboard) | Separate React app |

### Theme Colors (from `colors.dart`)
```dart
primary = #0F766E (teal)
primaryLight = #E7F1F1
primaryLightActive = #B5D5D2
secondary = #10B981 (green)
tertiary = #F59E0B (amber)
background = #FFFFFF
surface = #EFF4F3
border = #E2EAE8
textDark = #052927
textGrey = #5F7370
error = #DC2626
```

---

## Implementation Tasks

### Phase 1: User Chat System (Flutter)

#### 1.1 Create ContactAdminScreen
**File:** `frontend/lib/presentation/screens/contact_admin_screen.dart`

**Requirements:**
- Opens from Profile → "Contact admin" menu
- Calls `ConversationViewModel.startAdminConversation()`
- On success: navigates to `ChatPage` with the new conversation
- Shows loading/error states
- Uses BorrowCircle theme (AppColors, ScreenHeader, PrimaryButton)

**UI Design:**
```
┌─────────────────────────────────┐
│ ←  Contact Admin                │
├─────────────────────────────────┤
│  💬  Start a conversation with  │
│      the BorrowCircle support   │
│      team for help with:        │
│                                 │
│  • Account issues               │
│  • Loan disputes                │
│  • Technical problems           │
│  • Feature requests             │
│                                 │
│  [  Start Chat  ]  ← PrimaryBtn │
└─────────────────────────────────┘
```

#### 1.2 Polish ChatPage (Match Theme)
**File:** `frontend/lib/presentation/screens/chat_page.dart`

**Improvements needed:**
- ✅ Already uses `ScreenHeader`, `AppColors`
- ✅ MessageBubble uses `AppColors.primary` for sent, `AppColors.surface` for received
- ✅ ChatInputField uses `AppColors.primary` for send icon
- **Add:** Context banner showing loan/item title (already supports `contextNote`)
- **Add:** Pull-to-refresh for messages
- **Add:** Empty state with illustration when no messages
- **Add:** Typing indicator (optional, future)

#### 1.3 Polish ConversationListPage (Match Theme)
**File:** `frontend/lib/presentation/screens/conversation_list_screen.dart`

**Improvements needed:**
- ✅ Uses `ScreenHeader`, `AppColors`
- ✅ ConversationTile uses `UserAvatar`, `AppColors`
- **Add:** Pull-to-refresh (already has `RefreshIndicator`)
- **Add:** Empty state with CTA to start chat from loan/profile
- **Add:** Swipe-to-delete/archive (optional, future)

#### 1.4 Update ConversationTile for Visual Consistency
**File:** `frontend/lib/presentation/widgets/conversation_tile.dart`

**Current:** Uses `ListTile` with basic styling
**Target:** Match BorrowCircle card style (rounded corners, border, primaryLight background for unread)

```dart
// Target design:
Container(
  margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
  decoration: BoxDecoration(
    color: unread ? AppColors.primaryLight : Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: AppColors.border),
  ),
  child: ListTile(...),
)
```

#### 1.5 Update MessageBubble for Visual Consistency
**File:** `frontend/lib/presentation/widgets/message_bubble.dart`

**Current:** Basic alignment with primary/surface colors
**Target:** Match BorrowCircle bubble style (rounded corners, tail indicator, sender name for group context)

```dart
// Target design:
Container(
  constraints: BoxConstraints(maxWidth: width * 0.75),
  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  decoration: BoxDecoration(
    color: isMine ? AppColors.primary : AppColors.surface,
    borderRadius: BorderRadius.only(
      topLeft: Radius.circular(16),
      topRight: Radius.circular(16),
      bottomLeft: isMine ? Radius.circular(16) : Radius.zero,
      bottomRight: isMine ? Radius.zero : Radius.circular(16),
    ),
  ),
  child: Column(...),
)
```

#### 1.6 Update ChatInputField for Visual Consistency
**File:** `frontend/lib/presentation/widgets/chat_input_field.dart`

**Current:** Basic TextField with OutlineInputBorder
**Target:** Match BorrowCircle input style (filled, rounded, primary border on focus)

```dart
// Target design:
TextField(
  decoration: InputDecoration(
    hintText: 'Message',
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide(color: AppColors.primary, width: 2),
    ),
  ),
)
```

---

### Phase 2: Admin Chat System (React Admin Dashboard)

**Note:** The admin dashboard is a separate React app in `/admin` folder. This plan covers the chat-related screens only.

#### 2.1 Admin Support Chat List Page
**File:** `admin/src/pages/SupportChats/SupportChatsList.jsx`

**API:** `GET /api/admin/support-chats?page=1&limit=20`

**UI Design (matching BorrowCircle theme):**
```
┌─────────────────────────────────────────────────────────┐
│ BorrowCircle Admin    [Profile ▼]                       │
├─────────────────────────────────────────────────────────┤
│ ◀ Dashboard  │  Support Chats                          │
├─────────────────────────────────────────────────────────┤
│ Search [____________________]  [Filter: All ▼]          │
├─────────────────────────────────────────────────────────┤
│ ┌─────────────────────────────────────────────────────┐ │
│ │ 👤 John Doe                    14:32         3  ●   │ │
│ │ "Can you help with my loan?"                        │ │
│ └─────────────────────────────────────────────────────┘ │
│ ┌─────────────────────────────────────────────────────┐ │
│ │ 👤 Jane Smith                   10:15         0     │ │
│ │ "Item not returned yet"                             │ │
│ └─────────────────────────────────────────────────────┘ │
│ [Pagination: < 1 2 3 >]                                 │
└─────────────────────────────────────────────────────────┘
```

**Features:**
- Table/List view with: User avatar/name, last message preview, timestamp, unread badge
- Search by user name
- Filter: All / Unread only
- Pagination
- Click row → navigate to SupportChatDetail

#### 2.2 Admin Support Chat Detail Page
**File:** `admin/src/pages/SupportChats/SupportChatDetail.jsx`

**API:** `GET /api/admin/support-chats/:id/messages?page=1&limit=50`

**UI Design:**
```
┌─────────────────────────────────────────────────────────┐
│ BorrowCircle Admin    [Profile ▼]                       │
├─────────────────────────────────────────────────────────┤
│ ◀ Support Chats  │  John Doe                    [⋮]    │
├─────────────────────────────────────────────────────────┤
│                                                         │
│                              👤 John Doe  14:30        │
│                         ┌─────────────────────┐         │
│                         │ Can you help with   │         │
│                         │ my loan #12345?     │         │
│                         └─────────────────────┘         │
│                                                         │
│          ┌─────────────────────────────────────────┐   │
│  👤 Admin │ Sure! What seems to be the issue?      │   │
│  14:31    └─────────────────────────────────────────┘   │
│                                                         │
│                              👤 John Doe  14:32        │
│                         ┌─────────────────────┐         │
│                         │ The borrower hasn't │         │
│                         │ returned the item   │         │
│                         └─────────────────────┘         │
│                                                         │
├─────────────────────────────────────────────────────────┤
│ [Reply (optional): ___________________] [Send]          │
└─────────────────────────────────────────────────────────┘
```

**Features:**
- Message list with sender identification (Admin vs User)
- Auto-scroll to bottom on load
- Mark as read on open (API does this)
- **Optional:** Reply as admin (POST to same messages endpoint)
- Read-only by default (admin can choose to reply)
- Pull-to-refresh / pagination for older messages

#### 2.3 Shared Admin UI Components
**Files:** `admin/src/components/ui/`

| Component | Purpose | Theme |
|-----------|---------|-------|
| `Button.jsx` | Primary/Secondary/Outline variants | Primary: #0F766E |
| `Input.jsx` | Text inputs with label, error | Border: #E2EAE8, Focus: #0F766E |
| `Badge.jsx` | Unread count, status chips | Primary/Secondary/Error colors |
| `Avatar.jsx` | User initials fallback | PrimaryLight bg, Primary text |
| `Table.jsx` / `List.jsx` | Data display | Border: #E2EAE8 |
| `Pagination.jsx` | Page navigation | Primary color |
| `Sidebar.jsx` | Admin navigation | Background: #FFFFFF |
| `Header.jsx` | Top bar with user menu | Background: #FFFFFF |

#### 2.4 Admin Theme Configuration
**File:** `admin/src/styles/theme.js`

```javascript
export const theme = {
  colors: {
    primary: '#0F766E',
    primaryHover: '#0E6A63',
    primaryLight: '#E7F1F1',
    primaryLightActive: '#B5D5D2',
    secondary: '#10B981',
    tertiary: '#F59E0B',
    background: '#FFFFFF',
    surface: '#EFF4F3',
    border: '#E2EAE8',
    textDark: '#052927',
    textGrey: '#5F7370',
    error: '#DC2626',
    errorLight: '#FDECEC',
    success: '#10B981',
    successLight: '#E7F8F2',
  },
  // ... spacing, radius, shadows matching Flutter
};
```

---

## Integration Points

### Flutter → Backend
| Screen | API Calls | ViewModel |
|--------|-----------|-----------|
| ContactAdminScreen | `POST /api/chats/admin` | ConversationViewModel.startAdminConversation() |
| ConversationListPage | `GET /api/chats/my` | ConversationViewModel.load() |
| ChatPage | `GET/POST /api/chats/:id/messages`, `PATCH /api/chats/:id/read` | ChatViewModel |

### React Admin → Backend
| Screen | API Calls | Auth |
|--------|-----------|------|
| SupportChatsList | `GET /api/admin/support-chats` | Admin JWT (cookie) |
| SupportChatDetail | `GET /api/admin/support-chats/:id/messages` | Admin JWT (cookie) |

---

## File Structure Summary

### Flutter (frontend/lib)
```
presentation/
├── screens/
│   ├── contact_admin_screen.dart          # NEW
│   ├── chat_page.dart                     # POLISH
│   └── conversation_list_screen.dart      # POLISH
├── widgets/
│   ├── conversation_tile.dart             # POLISH
│   ├── message_bubble.dart                # POLISH
│   └── chat_input_field.dart              # POLISH
├── viewmodels/
│   ├── chat_viewmodel.dart                # EXISTING
│   └── conversation_viewmodel.dart        # EXISTING
└── routes/
    └── app_routes.dart                    # EXISTING (has chat, conversations)
```

### React Admin (admin/src)
```
pages/
└── SupportChats/
    ├── SupportChatsList.jsx               # NEW
    └── SupportChatDetail.jsx              # NEW
components/
└── ui/
    ├── Button.jsx                         # NEW
    ├── Input.jsx                          # NEW
    ├── Badge.jsx                          # NEW
    ├── Avatar.jsx                         # NEW
    ├── Table.jsx                          # NEW
    ├── Pagination.jsx                     # NEW
    ├── Sidebar.jsx                        # NEW
    └── Header.jsx                         # NEW
styles/
├── theme.js                               # NEW
├── globals.css                            # NEW
└── variables.css                          # NEW
hooks/
├── useAuth.jsx                            # NEW (if not exists)
└── useApi.jsx                             # NEW (if not exists)
contexts/
└── AuthContext.jsx                        # NEW (if not exists)
```

---

## Acceptance Criteria

### User Chat (Flutter)
- [ ] ContactAdminScreen opens from Profile → Contact admin
- [ ] ContactAdminScreen starts admin conversation and navigates to ChatPage
- [ ] ChatPage shows loan/item context banner when opened from loan/item
- [ ] Message bubbles match BorrowCircle design (colors, radius, tails)
- [ ] Conversation tiles match BorrowCircle card design
- [ ] Input field matches BorrowCircle filled style
- [ ] Unread badge shows on conversation list
- [ ] Pull-to-refresh works on both lists
- [ ] Empty states have helpful CTAs

### Admin Chat (React)
- [ ] SupportChatsList loads paginated conversations
- [ ] Search and filter work
- [ ] Unread badge shows correctly
- [ ] Clicking conversation opens SupportChatDetail
- [ ] SupportChatDetail loads messages with pagination
- [ ] Messages show sender (Admin vs User) with correct alignment
- [ ] Auto-scroll to bottom on new messages
- [ ] Theme colors match BorrowCircle exactly
- [ ] Responsive layout (desktop/tablet)

---

## Dependencies

### Flutter
- Already in pubspec.yaml: `provider`, `http`, `intl`
- No new dependencies needed

### React Admin
- New project: `npm create vite@latest admin -- --template react`
- Dependencies: `react-router-dom`, `axios`, `date-fns`
- Dev: `eslint`, `prettier`

---

## Testing Checklist

### Flutter
- [ ] Unit: ConversationViewModel.startAdminConversation()
- [ ] Unit: ChatViewModel.sendMessage()
- [ ] Widget: ContactAdminScreen renders and navigates
- [ ] Widget: ChatPage shows messages correctly
- [ ] Widget: ConversationTile shows unread badge
- [ ] Integration: Full flow Profile → Contact Admin → Chat

### React Admin
- [ ] Unit: SupportChatsList fetches and renders data
- [ ] Unit: SupportChatDetail loads messages
- [ ] E2E: Admin login → Support Chats → Open conversation → Read messages

---

## Rollout Order

1. **Flutter ContactAdminScreen** (1-2 hours) - Unblocks user support flow
2. **Flutter Chat UI Polish** (2-3 hours) - Visual consistency
3. **React Admin Setup + Theme** (2-3 hours) - Foundation
4. **React Admin SupportChatsList** (2-3 hours) - Core admin feature
5. **React Admin SupportChatDetail** (2-3 hours) - Core admin feature
6. **Integration Testing** (1-2 hours) - End-to-end verification

---

## Out of Scope (Future)
- Real-time WebSocket updates (currently polling)
- Admin reply from React dashboard
- Push notifications
- Message editing/deletion
- File/image sharing in chat
- Chat search within conversation
- Conversation archiving