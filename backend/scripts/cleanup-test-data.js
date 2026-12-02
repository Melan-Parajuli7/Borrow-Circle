/**
 * BorrowCircle — remove the rows the test suite leaves behind.
 *
 * The tests in `tests/` generate their own users, items, requests, loans and
 * chats with a random tag per run and delete them again in an `after` hook. If
 * a run is killed — Ctrl+C, a crash, a closed terminal — that hook never fires
 * and the rows stay in the database, where they show up in the admin panel and
 * in everyone's item / loan lists.
 *
 * This script deletes exactly those rows and nothing else. It matches on the
 * naming convention the tests already use, so a real user can never be hit:
 *
 *   full_name LIKE 'T %'         → "T Owner 1a2b3c4d", "T Camera 1a2b3c4d", ...
 *   email    LIKE '%_T@%' / ...   → "owner_1a2b3c4d@study.beds.ac.uk"
 *
 * Usage:
 *   node scripts/cleanup-test-data.js            # report + delete
 *   node scripts/cleanup-test-data.js --dry-run  # report only
 */

const { pool } = require("../src/config/db.config");

// Anything that matches either of these is considered test data. The patterns
// mirror what tests/*.test.js create.
const NAME_PATTERNS = [
  "T %", // full_name: "T Owner <tag>", "T Camera <tag>", ...
];

const EMAIL_PATTERNS = [
  "%_T@study.beds.ac.uk", // owner_<tag>@..., borrower_<tag>@..., admin_<tag>@...
  "%_T@patancollege.edu.np",
  "%e2e_%@study.beds.ac.uk", // api_e2e.test.js
  "%e2e_%@patancollege.edu.np",
  "%owner_%@study.beds.ac.uk", // fallbacks without a tag
  "%borrower_%@study.beds.ac.uk",
  "%admin_%@study.beds.ac.uk",
];

const dryRun = process.argv.includes("--dry-run");

async function main() {
  const client = await pool.connect();
  try {
    const users = await client.query(
      `SELECT id, full_name, email FROM users
        WHERE full_name LIKE ANY($1) OR email LIKE ANY($2)
        ORDER BY id`,
      [NAME_PATTERNS, EMAIL_PATTERNS],
    );

    if (users.rowCount === 0) {
      console.log("No test data found — the database is already clean.");
      return;
    }

    const ids = users.rows.map((r) => r.id);
    console.log(
      `Found ${users.rowCount} test user(s)${dryRun ? " (dry run, nothing deleted)" : ""}:`,
    );
    for (const row of users.rows) {
      console.log(`  #${row.id}  ${row.full_name}  <${row.email}>`);
    }

    if (dryRun) {
      const counts = await countChildren(client, ids);
      console.log(
        "\nRows that would be deleted:",
        JSON.stringify(counts, null, 2),
      );
      return;
    }

    await client.query("BEGIN");
    const counts = await countChildren(client, ids, client);

    // Users last: every other table is keyed off them.
    await client.query(`DELETE FROM users WHERE id = ANY($1)`, [ids]);
    await client.query("COMMIT");

    console.log("\nDeleted:", JSON.stringify(counts, null, 2));
    console.log("Test data removed.");
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    console.error("Cleanup failed:", err.message);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

/**
 * Deletes everything hanging off [userIds] in FK-safe order.
 *
 * The order matters: a loan references an item and a request, an item belongs
 * to a user, a conversation references users and (optionally) a loan. Children
 * always go first.
 */
async function countChildren(client, userIds, tx) {
  const runner = tx ?? client;
  const one = (sql, params) =>
    runner.query(sql, params).then((r) => Number(r.rows[0].n));

  const counts = { users: userIds.length };

  // messages belong to conversations, which belong to users
  counts.messages = await one(
    `SELECT count(*)::int AS n FROM messages
      WHERE conversation_id IN (
        SELECT id FROM conversations
        WHERE participant1_id = ANY($1) OR participant2_id = ANY($1))`,
    [userIds],
  );
  counts.conversations = await one(
    `SELECT count(*)::int AS n FROM conversations
      WHERE participant1_id = ANY($1) OR participant2_id = ANY($1)`,
    [userIds],
  );
  counts.reviews = await one(
    `SELECT count(*)::int AS n FROM reviews
      WHERE reviewer_id = ANY($1) OR reviewee_id = ANY($1)`,
    [userIds],
  );
  // a loan can be reached through its borrower, its owner, or its item
  counts.loans = await one(
    `SELECT count(*)::int AS n FROM loans
      WHERE borrower_id = ANY($1) OR owner_id = ANY($1)
         OR item_id IN (SELECT id FROM items WHERE owner_id = ANY($1))`,
    [userIds],
  );
  counts.borrow_requests = await one(
    `SELECT count(*)::int AS n FROM borrow_requests
      WHERE requester_id = ANY($1)
         OR item_id IN (SELECT id FROM items WHERE owner_id = ANY($1))`,
    [userIds],
  );
  counts.items = await one(
    `SELECT count(*)::int AS n FROM items WHERE owner_id = ANY($1)`,
    [userIds],
  );
  counts.refresh_tokens = await one(
    `SELECT count(*)::int AS n FROM refresh_tokens WHERE user_id = ANY($1)`,
    [userIds],
  );

  if (tx) {
    await tx.query(
      `DELETE FROM messages
        WHERE conversation_id IN (
          SELECT id FROM conversations
          WHERE participant1_id = ANY($1) OR participant2_id = ANY($1))`,
      [userIds],
    );
    await tx.query(
      `DELETE FROM conversations
        WHERE participant1_id = ANY($1) OR participant2_id = ANY($1)`,
      [userIds],
    );
    await tx.query(
      `DELETE FROM reviews
        WHERE reviewer_id = ANY($1) OR reviewee_id = ANY($1)`,
      [userIds],
    );
    await tx.query(
      `DELETE FROM loans
        WHERE borrower_id = ANY($1) OR owner_id = ANY($1)
           OR item_id IN (SELECT id FROM items WHERE owner_id = ANY($1))`,
      [userIds],
    );
    await tx.query(
      `DELETE FROM borrow_requests
        WHERE requester_id = ANY($1)
           OR item_id IN (SELECT id FROM items WHERE owner_id = ANY($1))`,
      [userIds],
    );
    await tx.query(`DELETE FROM items WHERE owner_id = ANY($1)`, [userIds]);
    await tx.query(
      `DELETE FROM refresh_tokens WHERE user_id = ANY($1)`,
      [userIds],
    );
  }

  return counts;
}

main();