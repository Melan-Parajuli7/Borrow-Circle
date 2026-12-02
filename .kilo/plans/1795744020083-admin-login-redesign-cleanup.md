# Admin Login Portal Redesign & Test Data Cleanup Plan

## Overview
1. **Redesign admin login page** to match the reference design (split-screen, glassmorphism, BorrowCircle branding)
2. **Remove test users/items** from database created by test files
3. **Clean up test infrastructure** to prevent future test data pollution

---

## Current State Analysis

### Admin Login Page (`admin/src/pages/Login.jsx`)
- ✅ Already has email/password with show password toggle
- ✅ No Google/Windows sign-in buttons
- ❌ Design doesn't match reference (code.html/screen.png) - missing split-screen, glassmorphism, decorative blobs

### Test Files Creating Test Data
| Test File | Creates | Cleanup |
|-----------|---------|---------|
| `tests/users_and_admins.test.js` | 2 users (admin + newbie) with `T Admin {TAG}` / `T New User {TAG}` | `after` hook deletes |
| `tests/api_e2e.test.js` | 3 users (owner, borrower, admin) + 1 item + requests + loans + chats | `after` hook deletes |
| `tests/deposit_insurance.test.js` | 3 users + 1+ items + requests + loans + chats | `after` hook deletes |

**Problem**: Tests use random TAGs but if tests crash mid-run, test data remains in DB.

### Database
- Uses PostgreSQL with tables: `users`, `items`, `loans`, `borrow_requests`, `conversations`, `messages`, `reviews`, `refresh_tokens`
- Test files create data with emails like `*_TAG@study.beds.ac.uk` or `*_TAG@patancollege.edu.np`

---

## Implementation Plan

### Phase 1: Admin Login Page Redesign

#### 1.1 Update CSS Variables (`admin/src/styles/variables.css`)
Add login-specific design tokens matching reference:
```css
/* Login page tokens - match reference design */
--color-login-grad-from: #0f766e;
--color-login-grad-to: #0a3d39;
--color-login-blob-1: #0f766e;
--color-login-blob-2: #10b981;
--color-login-card-bg: rgba(255, 255, 255, 0.9);
--color-login-card-border: rgba(255, 255, 255, 0.3);
--color-login-card-shadow: rgba(15, 118, 110, 0.15);
--color-login-card-inset: rgba(255, 255, 255, 0.4);
--color-login-fg: #052927;
--color-login-fg-subtitle: rgba(5, 41, 39, 0.7);
--color-login-fg-label: #052927;
--color-login-fg-footer: rgba(5, 41, 39, 0.5);
--color-login-input-bg: #ffffff;
--color-login-input-border: #e2eae8;
--color-login-input-focus: #0f766e;
--color-login-input-ring: rgba(15, 118, 110, 0.2);
--color-login-submit-bg: #0f766e;
--color-login-submit-fg: #ffffff;
--color-login-submit-bg-hover: #0e6a63;
--color-login-submit-fg-hover: #ffffff;
--color-login-error-bg: rgba(220, 38, 38, 0.1);
--color-login-error-border: #dc2626;
--color-logo-placeholder-bg: #e7f1f1;

/* Dark mode overrides */
@media (prefers-color-scheme: dark) {
  --color-login-grad-from: #0f766e;
  --color-login-grad-to: #0a3d39;
  --color-login-blob-1: #2dd4bf;
  --color-login-blob-2: #34d399;
  --color-login-card-bg: rgba(11, 25, 22, 0.9);
  --color-login-card-border: rgba(255, 255, 255, 0.15);
  --color-login-card-shadow: rgba(0, 0, 0, 0.3);
  --color-login-card-inset: rgba(255, 255, 255, 0.05);
  --color-login-fg: #ffffff;
  --color-login-fg-subtitle: rgba(255, 255, 255, 0.7);
  --color-login-fg-label: #ffffff;
  --color-login-fg-footer: rgba(255, 255, 255, 0.5);
  --color-login-input-bg: #122420;
  --color-login-input-border: #243e38;
  --color-login-input-focus: #2dd4bf;
  --color-login-input-ring: rgba(45, 212, 191, 0.2);
  --color-login-submit-bg: #2dd4bf;
  --color-login-submit-fg: #052927;
  --color-login-submit-bg-hover: #5eead4;
  --color-login-submit-fg-hover: #052927;
  --color-login-error-bg: rgba(248, 113, 113, 0.15);
  --color-login-error-border: #f87171;
  --color-logo-placeholder-bg: #0a3d39;
}
```

#### 1.2 Update Login Page CSS (`admin/src/pages/pages.module.css`)
- Redesign `.login-page` with split-screen layout
- Add decorative blobs (animated gradients)
- Glassmorphism card with backdrop-filter
- Match reference design: left branding panel (optional) or centered card with teal gradient background

#### 1.3 Update Login Component (`admin/src/pages/Login.jsx`)
- Keep existing email/password/show-password logic
- Update JSX to match new CSS classes
- Add BorrowCircle logo
- Ensure responsive (mobile: stacked, desktop: centered card)

### Phase 2: Database Test Data Cleanup

#### 2.1 Create Cleanup Script (`backend/scripts/cleanup-test-data.js`)
```javascript
// Run with: node backend/scripts/cleanup-test-data.js
// Deletes all test users/items with test email patterns

const { pool } = require('../src/config/db.config');

const TEST_EMAIL_PATTERNS = [
  '%_T%@study.beds.ac.uk',
  '%_T%@patancollege.edu.np',
  '%e2e_%@study.beds.ac.uk',
  '%owner_%@study.beds.ac.uk',
  '%borrower_%@study.beds.ac.uk',
  '%admin_%@study.beds.ac.uk',
];

async function cleanup() {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    
    // Find test user IDs
    const userRes = await client.query(`
      SELECT id FROM users 
      WHERE email LIKE ANY($1)
    `, [TEST_EMAIL_PATTERNS]);
    
    if (userRes.rows.length === 0) {
      console.log('No test users found');
      await client.query('COMMIT');
      return;
    }
    
    const userIds = userRes.rows.map(r => r.id);
    console.log(`Found ${userIds.length} test users to delete`);
    
    // Delete in correct order (FK constraints)
    await client.query(`DELETE FROM conversations WHERE participant1_id = ANY($1) OR participant2_id = ANY($1)`, [userIds]);
    await client.query(`DELETE FROM loans WHERE borrower_id = ANY($1) OR owner_id = ANY($1)`, [userIds]);
    await client.query(`DELETE FROM borrow_requests WHERE requester_id = ANY($1)`, [userIds]);
    await client.query(`DELETE FROM items WHERE owner_id = ANY($1)`, [userIds]);
    await client.query(`DELETE FROM reviews WHERE reviewer_id = ANY($1) OR reviewee_id = ANY($1)`, [userIds]);
    await client.query(`DELETE FROM refresh_tokens WHERE user_id = ANY($1)`, [userIds]);
    await client.query(`DELETE FROM users WHERE id = ANY($1)`, [userIds]);
    
    await client.query('COMMIT');
    console.log('Test data cleaned up successfully');
  } catch (err) {
    await client.query('ROLLBACK');
    console.error('Cleanup failed:', err);
  } finally {
    client.release();
    await pool.end();
  }
}

cleanup();
```

#### 2.2 Run Cleanup
Execute script to remove existing test data from database.

### Phase 3: Prevent Future Test Data Pollution

#### 3.1 Update Test Files - Use Transactions
Wrap each test file in a transaction that rolls back:
```javascript
// In each test file's before/after
before(async () => {
  await pool.query('BEGIN');
});

after(async () => {
  await pool.query('ROLLBACK'); // Instead of manual DELETE
});
```

#### 3.2 Alternative: Use Separate Test Database
Configure tests to use a separate test database (e.g., `borrowcircle_test`) that gets truncated before each test run.

---

## Files to Modify

| File | Action |
|------|--------|
| `admin/src/styles/variables.css` | Add login design tokens (light + dark) |
| `admin/src/pages/pages.module.css` | Redesign login page styles |
| `admin/src/pages/Login.jsx` | Update JSX to match new design |
| `backend/scripts/cleanup-test-data.js` | **NEW** - Database cleanup script |
| `backend/tests/users_and_admins.test.js` | Use transaction rollback |
| `backend/tests/api_e2e.test.js` | Use transaction rollback |
| `backend/tests/deposit_insurance.test.js` | Use transaction rollback |

---

## Validation Checklist

### Login Page
- [ ] Split-screen or centered card with teal gradient background
- [ ] Animated decorative blobs
- [ ] Glassmorphism card with backdrop blur
- [ ] BorrowCircle logo + "BorrowCircle Admin" title
- [ ] Email field with icon
- [ ] Password field with show/hide toggle
- [ ] Error display
- [ ] Sign in button (teal, white text)
- [ ] Footer text "Restricted area · BorrowCircle v1.0"
- [ ] Dark mode works correctly
- [ ] Responsive (mobile/desktop)

### Database Cleanup
- [ ] Script runs without errors
- [ ] All test users deleted (verify with `SELECT * FROM users WHERE email LIKE '%_T%@%'` )
- [ ] All test items deleted
- [ ] All test loans/requests/conversations deleted
- [ ] No orphaned records (refresh_tokens, messages, reviews)

### Test Infrastructure
- [ ] Tests still pass after transaction rollback changes
- [ ] No test data persists after test runs
- [ ] Parallel test runs don't conflict

---

## Out of Scope
- Google/Windows sign-in removal (already not present)
- User-facing login page (separate Flutter app)
- Password reset flow
- MFA/2FA
- Theme switcher on login page