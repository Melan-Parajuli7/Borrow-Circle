/**
 * BorrowCircle — shared test-row cleanup.
 *
 * The suite generates its own users with a random `TAG` per run and deletes
 * them again in an `after` hook. If that hook never fires — Ctrl+C, a crash, a
 * closed terminal — the rows stay in the database and show up in the admin
 * panel and in everyone's item lists.
 *
 * This helper fixes the two ways that happens:
 *
 *   1. It is **tag-scoped**. `node --test tests/*.test.js` runs the files in
 *      parallel, so a cleanup that matched every "test-looking" row would have
 *      one file delete another file's data mid-run. Passing this file's own
 *      `TAG` keeps every hook to its own rows.
 *   2. It survives a partial setup. The match is on the tag, so every row that
 *      tag touches goes — including rows made by a test *after* `before`, and
 *      rows from a run that was killed outright.
 *
 * Why not one big transaction that rolls back? The models query the shared
 * `pool`, so a `BEGIN` on one connection would not cover a query the pool
 * served from another connection. Row-level cleanup in `after` is the only
 * honest option here.
 */

const { pool } = require("../../src/config/db.config");

/**
 * Finds the users this run created, by [tag].
 *
 * Every test row carries the tag — "T Camera <tag>", "T Owner <tag>",
 * "owner_<tag>@study.beds.ac.uk" — so matching the users is enough: every
 * other table hangs off them.
 */
async function findTestUsers(tags) {
  const ids = new Set();
  for (const tag of tags) {
    const { rows } = await pool.query(
      `SELECT id FROM users WHERE email LIKE ? OR full_name LIKE ?`,
      [`%${tag}%`, `%${tag}%`],
    );
    for (const row of rows) ids.add(row.id);
  }
  return [...ids];
}

/**
 * Deletes every row belonging to the users tagged with [options.tag] (or
 * [options.tags], [options.ids]).
 *
 * @param {{tag?: string, tags?: string[], ids?: number[]}} options
 * @returns {Promise<{removed: number}>} how many user rows went away
 */
async function purgeTestData(options = {}) {
  const tags = [options.tag, ...(options.tags ?? [])].filter(Boolean);
  const ids = await findTestUsers(tags);

  const all = [...new Set([...(options.ids ?? []), ...ids])];
  if (!all.length) return { removed: 0 };

  const placeholders = all.map(() => "?").join(",");

  // Conversations go first, deliberately: `conversations.loan_id` and
  // `.item_id` are ON DELETE SET NULL, so removing a loan or an item first
  // would turn a loan/item thread into a bare "support" thread and collide
  // with a real one on the partial unique index. Deleting them up front keeps
  // that intermediate state from ever existing.
  await pool.query(
    `DELETE FROM conversations
      WHERE participant1_id IN (${placeholders}) OR participant2_id IN (${placeholders})`,
    [...all, ...all],
  );

  // Everything else — items, loans, requests, reviews, tokens, and any
  // conversation left over — hangs off the user rows with ON DELETE CASCADE.
  const { rowCount } = await pool.query(
    `DELETE FROM users WHERE id IN (${placeholders})`,
    all,
  );

  return { removed: rowCount };
}

module.exports = { purgeTestData, findTestUsers };