/**
 * BorrowCircle — delete a specific conversation and item, loan history included.
 *
 * This is the one-off fix for "I cannot delete my item even though the loan was
 * returned". Item deletes cascade into `loans` (ON DELETE CASCADE), and
 * `conversations.loan_id` is ON DELETE SET NULL, so a loan chat gets re-labelled
 * as a plain chat. When those two people already have a plain chat, the partial
 * unique index `idx_conversations_admin_unique` rejects it:
 *
 *   23505 idx_conversations_admin_unique Key (participant1_id, participant2_id)
 *   = (2, 6) already exists
 *
 * The API can never delete such an item, and the admin service blocks items
 * with any loan history, so the row has to go away directly. Children first,
 * one transaction, nothing else touched.
 *
 * Usage:
 *   node scripts/delete-conversation-and-item.js <conversationId> <itemId>
 *   node scripts/delete-conversation-and-item.js <conversationId> <itemId> --dry-run
 *   node scripts/delete-conversation-and-item.js <conversationId>            # chat only
 *   node scripts/delete-conversation-and-item.js --item 4                   # item only
 */

const { pool } = require("../src/config/db.config");

const args = process.argv.slice(2).filter((a) => !a.startsWith("--"));
const flags = new Set(process.argv.slice(2).filter((a) => a.startsWith("--")));
const dryRun = flags.has("--dry-run");

// "--conversation 7 --item 4" or positional "7 4"; flags win over positions.
const flagValue = (name) => {
  const i = process.argv.indexOf(name);
  if (i === -1) return null;
  const n = Number(process.argv[i + 1]);
  if (process.argv[i + 1] === undefined || !Number.isInteger(n))
    throw new Error(`${name} needs a numeric id, e.g. ${name} 4`);
  return n;
};

function parseArgs() {
  for (const arg of args) {
    if (!Number.isInteger(Number(arg)))
      throw new Error(`"${arg}" is not an id — pass numeric id(s) only`);
  }

  const positional = args.map(Number);
  let conversationId = flagValue("--conversation") ?? positional[0] ?? null;
  let itemId = flagValue("--item") ?? positional[1] ?? null;

  if (conversationId === null && itemId === null)
    throw new Error(
      "nothing to delete — pass a conversation id and/or an item id",
    );

  return { conversationId, itemId };
}

// Everything that hangs off the item's loans, so the FK never survives them.
async function countItem(client, itemId) {
  const one = (sql, params) =>
    client.query(sql, params).then((r) => Number(r.rows[0].n));

  const item = await client.query(
    `SELECT id, title, owner_id, is_available FROM items WHERE id = $1`,
    [itemId],
  );

  const loanIds = (
    await client.query(`SELECT id FROM loans WHERE item_id = $1`, [itemId])
  ).rows.map((r) => r.id);

  return {
    item: item.rows[0] ?? null,
    loanIds,
    counts: {
      loanConversations: await one(
        `SELECT count(*)::int AS n FROM conversations WHERE loan_id = ANY($1)`,
        [loanIds],
      ),
      loanMessages: await one(
        `SELECT count(*)::int AS n FROM messages WHERE conversation_id IN (
           SELECT id FROM conversations WHERE loan_id = ANY($1))`,
        [loanIds],
      ),
      reviews: await one(
        `SELECT count(*)::int AS n FROM reviews WHERE loan_id = ANY($1)`,
        [loanIds],
      ),
      loans: loanIds.length,
      borrowRequests: await one(
        `SELECT count(*)::int AS n FROM borrow_requests WHERE item_id = $1`,
        [itemId],
      ),
    },
  };
}

function countConversation(client, id) {
  return Promise.all([
    client.query(
      `SELECT id, item_id, loan_id, participant1_id, participant2_id
         FROM conversations WHERE id = $1`,
      [id],
    ),
    client.query(
      `SELECT count(*)::int AS n FROM messages WHERE conversation_id = $1`,
      [id],
    ),
  ]).then(([conv, msgs]) => ({
    conversation: conv.rows[0] ?? null,
    messages: Number(msgs.rows[0].n),
  }));
}

const usage = () =>
  console.log(
    "Usage:\n" +
      "  node scripts/delete-conversation-and-item.js <conversationId> <itemId>\n" +
      "  node scripts/delete-conversation-and-item.js <conversationId> <itemId> --dry-run\n" +
      "  node scripts/delete-conversation-and-item.js --conversation 7\n" +
      "  node scripts/delete-conversation-and-item.js --item 4\n",
  );

async function main() {
  let conversationId, itemId;
  const client = await pool.connect();
  try {
    ({ conversationId, itemId } = parseArgs());
    console.log(dryRun ? "Dry run — nothing will be deleted.\n" : "");

    let plan = { conversation: null, messages: 0, item: null, loanIds: [] };
    let counts = {};

    if (conversationId !== null) {
      const c = await countConversation(client, conversationId);
      plan = { ...plan, ...c };
      if (!c.conversation)
        throw new Error(`Conversation ${conversationId} does not exist`);
      console.log(
        `Conversation #${conversationId}: ${c.messages} message(s) will be deleted with it (CASCADE).`,
      );
      console.log(`  ${JSON.stringify(c.conversation)}`);
    }

    if (itemId !== null) {
      const i = await countItem(client, itemId);
      if (!i.item) throw new Error(`Item ${itemId} does not exist`);
      plan = { ...plan, ...i };
      counts = i.counts;
      console.log(
        `\nItem #${itemId} "${i.item.title}" (owner ${i.item.owner_id}) has ` +
          `${i.loanIds.length} loan(s) — ${JSON.stringify(i.loanIds)}.`,
      );
      console.log("Rows that go with it:", JSON.stringify(counts, null, 2));
    }

    if (dryRun) {
      console.log("\nNothing was deleted. Re-run without --dry-run to apply.");
      return;
    }

    await client.query("BEGIN");

    // The item's own loan chats first: this is the pair that collides. Without
    // it the loan's SET NULL would turn the loan chat into a second admin chat.
    if (itemId !== null && plan.loanIds.length > 0) {
      await client.query(`DELETE FROM messages WHERE conversation_id IN (
          SELECT id FROM conversations WHERE loan_id = ANY($1))`, [plan.loanIds]);
      await client.query(
        `DELETE FROM conversations WHERE loan_id = ANY($1)`,
        [plan.loanIds],
      );
      await client.query(`DELETE FROM reviews WHERE loan_id = ANY($1)`, [
        plan.loanIds,
      ]);
      await client.query(`DELETE FROM loans WHERE item_id = $1`, [itemId]);
    }
    if (itemId !== null) {
      await client.query(`DELETE FROM borrow_requests WHERE item_id = $1`, [
        itemId,
      ]);
      await client.query(`DELETE FROM items WHERE id = $1`, [itemId]);
      console.log(`\nDeleted item #${itemId} "${plan.item.title}" and its history.`);
    }

    if (conversationId !== null) {
      const { rowCount } = await client.query(
        `DELETE FROM conversations WHERE id = $1`,
        [conversationId],
      );
      console.log(
        rowCount > 0
          ? `Deleted conversation #${conversationId} and its ${plan.messages} message(s).`
          : `Conversation #${conversationId} was already removed with the item's loan history.`,
      );
    }

    await client.query("COMMIT");
    console.log("Done.");
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    console.error("Cleanup failed:", err.message);
    if (/nothing to delete|is not an id|needs a numeric id/.test(err.message))
      usage();
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

if (require.main === module) main();
module.exports = { parseArgs };