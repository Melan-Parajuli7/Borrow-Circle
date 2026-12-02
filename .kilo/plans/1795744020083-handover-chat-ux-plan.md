# HandoverScreen & Chat UX Improvements Plan

## Overview
Two independent feature sets:
1. **HandoverScreen** - Sticky header, refresh status button styling, QR/code sync
2. **Chat System** - Enter key send, WhatsApp-style read receipts (ticks)

---

## Part 1: HandoverScreen Improvements

### Current Structure (handover_screen.dart:132-156)
```dart
Scaffold(
  body: SafeArea(
    child: Column(
      children: [
        const ScreenHeader(title: 'Confirm handover'),  // NOT sticky
        Expanded(
          child: _loading ? ... : _body(...),  // SingleChildScrollView inside
        ),
      ],
    ),
  ),
)
```

### Required Changes

#### 1.1 Sticky Header (Fixed Overlay)
- Move `ScreenHeader` OUT of the `Column` and wrap with `Stack` or use `CustomScrollView` with `SliverAppBar`
- Header stays fixed at top, content scrolls underneath
- Back button + title "Confirm handover" always visible

#### 1.2 Refresh Status Button Styling (Owner Side)
Current (line 296-299):
```dart
OutlinedButton(
  onPressed: _load,
  child: const Text('Refresh status'),
)
```

New Design:
- **Background**: Primary color (`scheme.primary`)
- **Text**: White (`scheme.onPrimary`)
- **Icon**: Refresh icon + "Refresh status" text
- **State**: Loading spinner when refreshing

#### 1.3 Borrower Side - Code/QR Regeneration
When owner clicks "Refresh status":
- Backend generates new handover code (or confirms existing)
- Borrower's screen should auto-update (polling or push)
- QR code regenerates with new code
- Display 6-digit code boxes update

**Question**: Does backend support code regeneration? Need to check `loan.services.js` for handover code logic.

#### 1.4 Same Changes for Lender (Owner) Side
- Owner sees "Refresh status" button (already exists)
- Apply same primary-color styling
- When owner refreshes, borrower's code updates

---

## Part 2: Chat System Improvements

### 2.1 Enter Key Send (Desktop/Laptop)
**Current** (`chat_input_field.dart:61-62`):
```dart
textInputAction: TextInputAction.send,
onSubmitted: (_) => _send(),
```
✅ Already implemented - works on mobile keyboard "Send" action
**Need**: Also handle `RawKeyboardListener` for physical Enter key on desktop/web

### 2.2 Read Receipts (WhatsApp-Style Ticks)

#### Data Model (Already Exists)
- `MessageModel.isRead` (bool) - from backend `messages.is_read`
- Backend: `markAsRead` marks other side's messages as read
- ChatViewModel calls `markRead()` on refresh if unread messages exist

#### UI Requirements
For **sent messages** (isMine=true):
- **Single grey tick** (✓) = message sent/delivered to server
- **Double blue ticks** (✓✓) = message read by recipient (`isRead == true`)

For **received messages** (isMine=false):
- No ticks needed (sender sees ticks)

#### MessageBubble Changes
Add tick indicators below timestamp for `isMine` messages:
```
[Message text]
[Time]  ✓✓ (blue)  or  ✓ (grey)
```

#### Backend Integration
- `ChatViewModel.refresh()` already calls `markRead()` for unread messages
- Need to ensure `isRead` updates trigger UI rebuild
- Current polling (5s) should pick up read status changes

---

## Implementation Plan

### Phase 1: HandoverScreen Sticky Header & Refresh Button

**Files**: `handover_screen.dart`

1. **Restructure Scaffold** with `CustomScrollView` + `SliverAppBar`:
   ```dart
   Scaffold(
     body: CustomScrollView(
       slivers: [
         SliverAppBar(
           pinned: true,  // Sticky
           title: Text('Confirm handover'),
           leading: BackButton(),
           backgroundColor: scheme.surface,
           elevation: 1,
         ),
         SliverFillRemaining(
           hasScrollBody: false,
           child: _bodyContent(),  // Scrollable content
         ),
       ],
     ),
   )
   ```

2. **Update Refresh Status Button** (Owner side, line 296-299):
   ```dart
   FilledButton.icon(
     icon: busy ? SizedBox(...) : Icon(Icons.refresh),
     label: Text('Refresh status'),
     style: FilledButton.styleFrom(
       backgroundColor: scheme.primary,
       foregroundColor: scheme.onPrimary,
     ),
     onPressed: busy ? null : _load,
   )
   ```

3. **Add Auto-refresh for Borrower** (polling when awaiting handover):
   - Add `_refreshTimer` in State
   - Poll every 3-5 seconds when `loan.awaitingHandover && !isOwner`
   - Update code + QR when `_loan?.handoverCode` changes

### Phase 2: Chat - Enter Key on Desktop

**Files**: `chat_input_field.dart`

Add `RawKeyboardListener` wrapper:
```dart
RawKeyboardListener(
  focusNode: FocusNode(),
  autofocus: true,
  onKey: (event) {
    if (event.isKeyPressed(LogicalKeyboardKey.enter) && 
        !event.isShiftPressed) {
      _send();
    }
  },
  child: TextField(...),
)
```

### Phase 3: Chat - Read Receipt Ticks

**Files**: `message_bubble.dart`, `message_model.dart` (if needed)

1. **Add tick icons** in MessageBubble for `isMine` messages:
   ```dart
   // After timestamp row
   if (isMine)
     Row(
       mainAxisSize: MainAxisSize.min,
       children: [
         Icon(
           message.isRead ? Icons.done_all : Icons.done,
           size: 16,
           color: message.isRead ? Colors.blue : scheme.onPrimary.withValues(alpha: 0.7),
         ),
       ],
     )
   ```

2. **Ensure real-time updates**:
   - ChatViewModel already polls every 5s
   - `isRead` field comes from API
   - When recipient reads, their `markRead()` call updates backend
   - Next poll picks up `isRead: true` → UI rebuilds with blue ticks

---

## Backend Verification Needed

| Feature | Backend Status | Action |
|---------|---------------|--------|
| Handover code regeneration | Unknown | Check `loan.services.js` |
| Message `is_read` field | ✅ Exists | Ready |
| `markAsRead` endpoint | ✅ Exists | Ready |
| Real-time (WebSocket) | ❌ Not implemented | Polling OK for now |

---

## Open Questions

1. **Handover code regeneration**: Does backend support generating new code on refresh? If not, "Refresh status" just re-fetches current state.

2. **Polling vs Push**: Current 5s polling for chat - acceptable for read receipts? Or need WebSocket?

3. **Tick colors**: 
   - Single tick: Grey (`scheme.onPrimary.withValues(alpha: 0.7)`)
   - Double tick: Blue (`Colors.blue` or `scheme.primary`)?
   - WhatsApp uses green for double, but BorrowCircle uses blue primary

4. **Desktop detection**: `RawKeyboardListener` works on all platforms but only needed for desktop/web. Add `kIsWeb || Platform.isWindows || Platform.isMacOS || Platform.isLinux` guard?

5. **Message status enum**: Currently only `isRead` (bool). Need "delivered" vs "read" distinction? WhatsApp has 3 states: sent (1 grey), delivered (2 grey), read (2 blue). Current backend only has sent/read.

---

## Acceptance Criteria

### HandoverScreen
- [x] Header (back + title) stays fixed at top while scrolling
- [x] "Refresh status" button: primary background, white text, refresh icon
- [x] Button shows loading state when refreshing
- [x] Borrower screen auto-updates code/QR when owner refreshes (polling)
- [x] Same styling applied to owner's refresh button

### Chat
- [x] Pressing Enter (physical keyboard) sends message on desktop/web
- [x] Sent messages show single grey tick initially
- [x] Sent messages show double blue tick when `isRead == true`
- [x] Ticks update in real-time (within polling interval)
- [x] No ticks on received messages

---

## Files to Modify

| File | Changes |
|------|---------|
| `handover_screen.dart` | Sticky header, styled refresh button, borrower polling |
| `chat_input_field.dart` | RawKeyboardListener for Enter key |
| `message_bubble.dart` | Read receipt ticks for sent messages |
| `chat_viewmodel.dart` | (Optional) Optimize polling for read status |

---

## Dependencies

- No new packages needed
- Uses existing `qr_flutter`, `provider`, Flutter SDK
- Backend endpoints already exist