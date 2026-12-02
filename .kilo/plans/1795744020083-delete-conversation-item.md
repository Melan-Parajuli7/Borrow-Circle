# Database Cleanup Plan: Delete Conversation 7 & Item

## Context
User wants to delete:
1. **Conversation ID 7** - a chat conversation
2. **An item** (ID unknown) - previously attempted deletion that may have failed

## Database Constraints (from migrations)

### Conversations Table
| Column | FK Reference | On Delete |
|--------|--------------|-----------|
| `loan_id` | `loans(id)` | `SET NULL` |
| `item_id` | `items(id)` | `SET NULL` |
| `participant1_id` | `users(id)` | `CASCADE` |
| `participant2_id` | `users(id)` | `CASCADE` |

### Messages Table
| Column | FK Reference | On Delete |
|--------|--------------|-----------|
| `conversation_id` | `conversations(id)` | `CASCADE` |
| `sender_id` | `users(id)` | `CASCADE` |

### Admin Delete Logic (admin.models.js)
- `itemHasLoans(itemId)` - checks `SELECT 1 FROM loans WHERE item_id = $1`
- Blocks delete if **any loan exists** (past or active)

## Deletion Order Required

### 1. Delete Conversation 7
```sql
-- Messages auto-delete via CASCADE
DELETE FROM conversations WHERE id = 7;
```

### 2. Delete Item
**Problem**: Admin service blocks if item has any loan history.

**Options**:
- **Option A**: Delete loans first (cascades to reviews), then item
- **Option B**: Use direct SQL to bypass admin check
- **Option C**: Soft-delete item (set `is_available = false`)

## Plan

### Step 1: Verify Conversation 7 Exists
```sql
SELECT id, loan_id, item_id, participant1_id, participant2_id, created_at
FROM conversations WHERE id = 7;
```

### Step 2: Delete Conversation 7
```sql
DELETE FROM conversations WHERE id = 7;
-- Messages cascade automatically
```

### Step 3: Identify Target Item
User needs to specify which item. If unknown, list items with loan history:
```sql
SELECT i.id, i.title, i.owner_id, COUNT(l.id) as loan_count
FROM items i
LEFT JOIN loans l ON l.item_id = i.id
GROUP BY i.id
HAVING COUNT(l.id) > 0
ORDER BY i.created_at DESC;
```

### Step 4: Delete Item (with loan cleanup)
If item has loans, must delete loans first:
```sql
BEGIN;

-- 1. Delete conversations linked to item's loans
DELETE FROM conversations WHERE loan_id IN (SELECT id FROM loans WHERE item_id = $ITEM_ID);

-- 2. Delete reviews on those loans
DELETE FROM reviews WHERE loan_id IN (SELECT id FROM loans WHERE item_id = $ITEM_ID);

-- 3. Delete loans for this item
DELETE FROM loans WHERE item_id = $ITEM_ID;

-- 4. Delete borrow requests for this item
DELETE FROM borrow_requests WHERE item_id = $ITEM_ID;

-- 5. Finally delete the item
DELETE FROM items WHERE id = $ITEM_ID;

COMMIT;
```

## Script to Create
Create `backend/scripts/delete-conversation-and-item.js`:
```javascript
const { pool } = require('../src/config/db.config');

async function deleteConversation(conversationId) {
  const result = await pool.query('DELETE FROM conversations WHERE id = $1', [conversationId]);
  console.log(`Deleted conversation ${conversationId}: ${result.rowCount} row(s)`);
}

async function deleteItemWithLoans(itemId) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    
    // Check loans
    const loans = await client.query('SELECT id FROM loans WHERE item_id = $1', [itemId]);
    const loanIds = loans.rows.map(r => r.id);
    
    if (loanIds.length > 0) {
      // Delete conversations for these loans
      await client.query('DELETE FROM conversations WHERE loan_id = ANY($1)', [loanIds]);
      // Delete reviews
      await client.query('DELETE FROM reviews WHERE loan_id = ANY($1)', [loanIds]);
      // Delete loans
      await client.query('DELETE FROM loans WHERE item_id = $1', [itemId]);
    }
    
    // Delete borrow requests
    await client.query('DELETE FROM borrow_requests WHERE item_id = $1', [itemId]);
    
    // Delete item
    const result = await client.query('DELETE FROM items WHERE id = $1', [itemId]);
    console.log(`Deleted item ${itemId}: ${result.rowCount} row(s)`);
    
    await client.query('COMMIT');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

// Usage
const CONVERSATION_ID = 7;
const ITEM_ID = 123; // User must provide

await deleteConversation(CONVERSATION_ID);
await deleteItemWithLoans(ITEM_ID);
await pool.end();
```

## Validation
- [ ] Conversation 7 no longer exists
- [ ] Messages for conversation 7 deleted
- [ ] Target item deleted
- [ ] All related loans, requests, reviews deleted
- [ ] No orphaned conversations (loan_id/item_id set to NULL)

## Open Questions
1. **What is the item ID?** User must specify.
2. **Force delete vs. soft delete?** If item has loan history, admin UI blocks. Direct SQL bypasses this.
3. **Keep user accounts?** Yes - only deleting conversation + item data.