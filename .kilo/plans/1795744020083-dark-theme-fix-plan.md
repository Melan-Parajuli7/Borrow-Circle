# BorrowCircle - Dark Theme Fix Plan

## Problem Statement
The dark theme infrastructure exists in both apps but **many components use hardcoded colors** (`Colors.white`, `Colors.black`, `#fff`) that don't adapt to dark mode, causing visual inconsistencies.

---

## Root Cause Analysis

### Flutter App
- `AppTheme.dark` uses proper `ColorScheme` with `AppColors` dark palette ✅
- **But** 46+ occurrences of hardcoded `Colors.white`/`Colors.black` in widgets
- These bypass the theme system entirely

### Admin React App
- CSS variables with `@media (prefers-color-scheme: dark)` and `[data-theme="dark"]` ✅
- **But** 33+ occurrences of hardcoded `#fff`/`#ffffff`/`white` in CSS
- Some components don't use CSS variables

---

## Files to Fix

### Flutter - Hardcoded Color Audit

| File | Line | Current | Fix |
|------|------|---------|-----|
| `conversation_tile.dart` | 50 | `Colors.white` | `Theme.of(context).colorScheme.surface` |
| `conversation_tile.dart` | 113 | `Colors.white` | `Theme.of(context).colorScheme.onPrimary` |
| `message_bubble.dart` | 63 | `Colors.white` | `Theme.of(context).colorScheme.onPrimary` |
| `message_bubble.dart` | 73 | `Colors.white.withValues(alpha: 0.7)` | `Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.7)` |
| `chat_input_field.dart` | 102 | `Colors.white` | `Theme.of(context).colorScheme.onPrimary` |
| `chat_input_field.dart` | 105 | `Colors.white` | `Theme.of(context).colorScheme.onPrimary` |
| `handover_screen.dart` | 476, 495 | `Colors.white` | `Theme.of(context).colorScheme.surface` / `onSurface` |
| `profile_screen.dart` | 54, 700 | `Colors.white` | `Theme.of(context).colorScheme.surface` |
| `qr_scanner_screen.dart` | 114, 119, 174, 186 | `Colors.white` | Theme-aware colors |
| `qr_scanner_screen.dart` | 165 | `Colors.black.withValues(alpha: 0.45)` | `Theme.of(context).colorScheme.scrim` |
| `home_screen.dart` | 318 | `Colors.white` | Theme-aware |
| `map_screen.dart` | 82, 88 | `Colors.grey` | `AppColors.textGrey` / `textMutedDark` |
| `notifications_screen.dart` | 63 | `Colors.white` | Theme-aware |
| `tasks_screen.dart` | 258, 540 | `Colors.white` | Theme-aware |
| `welcome_screen.dart` | 74 | `Colors.white` | Theme-aware |
| `item_item.dart` | 38 | `Colors.white` | Theme-aware |
| `custom_button.dart` | 34, 47 | `Colors.white` | Theme-aware |
| `app_widgets.dart` | 151, 462 | `Colors.white` | Theme-aware |

### Admin - Hardcoded Color Audit

| File | Line | Current | Fix |
|------|------|---------|-----|
| `layout.module.css` | 104 | `#fff` | `var(--color-sidebar-fg)` |
| `ui.module.css` | 23 | `#fff` | `var(--color-btn-primary-fg)` |
| `pages.module.css` | 143, 151, 158, 174, 194, 201, 204, 207, 210, 223 | `#fff` / `#ffffff` | Use CSS variables with dark mode support |

---

## Implementation Tasks

### Phase 1: Flutter Widget Fixes (High Impact)

#### 1.1 Conversation Tile
```dart
// conversation_tile.dart:50
Container(
  color: hasUnread ? AppColors.primaryLight : Theme.of(context).colorScheme.surface,
  // ...
)

// conversation_tile.dart:113
Text(
  // ...
  style: TextStyle(
    color: Theme.of(context).colorScheme.onPrimary, // or onSurfaceVariant
    fontSize: 11,
    fontWeight: FontWeight.w600,
  ),
)
```

#### 1.2 Message Bubble
```dart
// message_bubble.dart:63, 73
style: TextStyle(
  color: isMine 
    ? Theme.of(context).colorScheme.onPrimary 
    : Theme.of(context).colorScheme.onSurface,
)
// Time text:
style: TextStyle(
  color: isMine
    ? Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.7)
    : Theme.of(context).colorScheme.onSurfaceVariant,
)
```

#### 1.3 Chat Input Field
```dart
// chat_input_field.dart:102, 105
Icon(
  Icons.send,
  color: Theme.of(context).colorScheme.onPrimary,
  size: 20,
),
```

#### 1.4 Handover Screen
Replace all `Colors.white` containers with `Theme.of(context).colorScheme.surface` and text with `onSurface`.

#### 1.5 QR Scanner Screen
Use `Theme.of(context).colorScheme` for app bar, buttons, and overlay colors.

#### 1.6 Profile Screen
Replace hardcoded white backgrounds with `Theme.of(context).colorScheme.surface`.

#### 1.7 Other Screens
Fix `home_screen.dart`, `map_screen.dart`, `notifications_screen.dart`, `tasks_screen.dart`, `welcome_screen.dart`, `item_item.dart`, `custom_button.dart`, `app_widgets.dart`.

### Phase 2: Admin CSS Fixes

#### 2.1 Layout CSS
```css
/* layout.module.css:104 */
.nav-badge {
  color: var(--color-sidebar-fg); /* instead of #fff */
}
```

#### 2.2 UI CSS
```css
/* ui.module.css:23 */
.btn-danger { 
  background: var(--color-danger-bg); 
  color: var(--color-btn-primary-fg); /* instead of #fff */
}
```

#### 2.3 Pages CSS
Replace all `#fff`/`#ffffff` with appropriate CSS variables. The login page already has dark mode overrides but should use variables consistently.

### Phase 3: Verify Theme Coverage

#### 3.1 Flutter
- [ ] Run app in dark mode (`ThemeMode.dark`)
- [ ] Check all screens: conversations, chat, profile, handover, QR scanner, home, loans, items, groups, etc.
- [ ] Verify no white backgrounds in dark mode
- [ ] Verify text contrast meets WCAG AA

#### 3.2 Admin
- [ ] Open admin in dark mode (OS setting or `data-theme="dark"`)
- [ ] Check all pages: dashboard, users, items, loans, requests, reviews, support chats
- [ ] Verify sidebar, header, tables, modals, forms
- [ ] Verify no hardcoded white backgrounds

---

## Color Mapping Reference

### Flutter (AppColors → ColorScheme)
| Light | Dark | ColorScheme Slot |
|-------|------|------------------|
| `AppColors.background` (#FFFFFF) | `AppColors.backgroundDark` (#0B1916) | `surfaceContainerLowest`, `surfaceContainerLow` |
| `AppColors.surface` (#EFF4F3) | `AppColors.surfaceDark` (#122420) | `surface`, `surfaceContainer`, `surfaceContainerHigh` |
| `AppColors.border` (#E2EAE8) | `AppColors.borderDark` (#243E38) | `outline`, `outlineVariant`, `surfaceContainerHighest` |
| `AppColors.textDark` (#052927) | `AppColors.textLight` (#FFFFFF) | `onSurface` |
| `AppColors.textGrey` (#5F7370) | `AppColors.textMutedDark` (#9CB4AE) | `onSurfaceVariant` |
| `AppColors.primary` (#0F766E) | `AppColors.primary` (#0F766E) | `primary` (brand), `inversePrimary` |
| `AppColors.primaryLight` (#E7F1F1) | `AppColors.primaryLight` (#0A3D39) | `primaryContainer` |
| `AppColors.primaryLightActive` (#B5D5D2) | `AppColors.primaryLightActive` (#1A5C56) | — |

### Admin (CSS Variables)
| Light | Dark | Variable |
|-------|------|----------|
| `#ffffff` | `#0b1916` | `--color-surface` |
| `#eff4f3` | `#122420` | `--color-background` |
| `#e2eae8` | `#243e38` | `--color-border` |
| `#052927` | `#ffffff` | `--color-text-dark` |
| `#5f7370` | `#9cb4ae` | `--color-text-grey` |

---

## Validation Checklist

### Flutter
- [ ] `ConversationListPage` - cards use surface color, unread badge readable
- [ ] `ChatPage` - bubbles, input field, context banner all theme-aware
- [ ] `ProfileScreen` - background, cards, avatar, stats all dark-compatible
- [ ] `HandoverScreen` - code display, QR, input field, buttons
- [ ] `QrScannerScreen` - app bar, torch button, scan overlay
- [ ] `HomeScreen` - app bar, item cards, FAB
- [ ] `LoansScreen` / `ItemsScreen` / `GroupsScreen` - lists, cards
- [ ] `NotificationsScreen` - list items, empty state
- [ ] `TasksScreen` - cards, dialogs
- [ ] `WelcomeScreen` / `AuthScreen` - forms, buttons

### Admin
- [ ] `Dashboard` - stats cards, charts
- [ ] `UsersList` / `UserDetail` - table, cards, modal
- [ ] `ItemsList` / `ItemDetail` - table, cards, modal
- [ ] `LoansList` / `LoanDetail` - table, cards
- [ ] `RequestsList` / `RequestDetail` - table, cards
- [ ] `ReviewsList` / `ReviewDetail` - table, cards
- [ ] `SupportChatsList` / `SupportChatDetail` - table, chat thread, reply input
- [ ] `Sidebar` - brand, nav links, badge
- [ ] `Header` - user avatar, logout button
- [ ] `Login` - form, submit button (already has dark override)

---

## Out of Scope
- Deposit/Insurance system (deferred)
- Admin reply to support chats (separate feature)
- Theme switcher UI (already exists in AccountViewModel)
- New color palette design (using existing AppColors)

---

## Dependencies
- None - purely replacing hardcoded colors with theme-aware equivalents