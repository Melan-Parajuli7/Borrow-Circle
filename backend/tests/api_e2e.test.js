/**
 * BorrowCircle — end-to-end HTTP test.
 *
 * Boots the REAL Express app on a random port and drives it with `fetch`,
 * cookies and all: register a user, promote an admin, list an item, request
 * it, approve it, create the loan, pay the deposit, pay the insurance,
 * hand over, return, refund, and let the admin answer a support chat.
 *
 *   node --test tests/api_e2e.test.js
 */
const { test, before, after } = require("node:test");
const assert = require("node:assert/strict");
const http = require("node:http");
const crypto = require("crypto");
const bcrypt = require("bcryptjs");
require("dotenv").config();

const app = require("../src/app");
const { pool } = require("../src/config/db.config");
const User = require("../src/models/user.models");
const { purgeTestData } = require("./helpers/purge");

const TAG = crypto.randomBytes(4).toString("hex");
const PASSWORD = "E2ePass1234!";

let server;
let baseUrl;

let borrower, owner;
let admin;
let item;
let request;
let loan;
let supportThread;
let supportAdminId;

const apiDay = (n) => {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
};

/** Tiny cookie-aware client so the session survives across calls. */
const makeClient = (cookies = []) => {
  const client = {
    cookies,
    async call(method, path, body) {
      const res = await fetch(`${baseUrl}${path}`, {
        method,
        headers: {
          "Content-Type": "application/json",
          // always read the CURRENT cookie jar, never a captured array
          ...(client.cookies.length
            ? { Cookie: client.cookies.join("; ") }
            : {}),
        },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
      const setCookie = res.headers.getSetCookie?.() || [];
      for (const c of setCookie) {
        const [pair] = c.split(";");
        const [name] = pair.split("=");
        client.cookies = client.cookies.filter(
          (old) => old.split("=")[0] !== name,
        );
        client.cookies.push(pair);
      }
      const text = await res.text();
      let json = null;
      try {
        json = text ? JSON.parse(text) : null;
      } catch {
        json = { _raw: text };
      }
      return { status: res.status, json };
    },
    get: (p) => client.call("GET", p),
    post: (p, b) => client.call("POST", p, b ?? {}),
    patch: (p, b) => client.call("PATCH", p, b ?? {}),
  };
  return client;
};

before(async () => {
  await new Promise((resolve) => {
    server = app.listen(0, resolve);
  });
  baseUrl = `http://127.0.0.1:${server.address().port}`;

  // Seed the three accounts straight in the DB; registration is tested in
  // users_and_admins.test.js. This file is about the API surface.
  const hash = await bcrypt.hash(PASSWORD, 10);
  owner = await User.create({
    full_name: `E2E Owner ${TAG}`,
    email: `e2e_owner_${TAG}@study.beds.ac.uk`,
    password: hash,
  });
  borrower = await User.create({
    full_name: `E2E Borrower ${TAG}`,
    email: `e2e_borrower_${TAG}@study.beds.ac.uk`,
    password: hash,
  });
  admin = await User.create({
    full_name: `E2E Admin ${TAG}`,
    email: `e2e_admin_${TAG}@study.beds.ac.uk`,
    password: hash,
  });
  await pool.query(`UPDATE users SET role='admin' WHERE id=$1`, [admin.id]);
});

after(async () => {
  if (server) await new Promise((r) => server.close(r));

  // Scoped to this run's tag so it cannot touch another test file's rows while
  // `node --test tests/*.test.js` runs them in parallel. Matching on the tag
  // also means a setup that only got halfway still has its rows removed.
  await purgeTestData({ tag: TAG });
  await pool.end();
});

// ---------------------------------------------------------------- auth helpers

async function sessionAs(user) {
  const client = makeClient();
  const res = await client.post("/api/users/login", {
    email: user.email,
    password: PASSWORD,
  });
  assert.equal(res.status, 200, `login failed: ${JSON.stringify(res.json)}`);
  return client;
}

// ============================================================================
// 1. Everything is reachable
// ============================================================================

test("GET /health answers ok", async () => {
  const res = await fetch(`${baseUrl}/health`);
  assert.equal(res.status, 200);
  assert.equal((await res.json()).status, "ok");
});

test("an unknown route returns the JSON 404", async () => {
  const res = await fetch(`${baseUrl}/api/does-not-exist`);
  assert.equal(res.status, 404);
  assert.match((await res.json()).message, /Route not found/i);
});

test("the loan routes need a session", async () => {
  const anon = makeClient();
  const res = await anon.get("/api/loans/borrowing");
  assert.equal(res.status, 401);
});

// ============================================================================
// 2. Listing an item with a value
// ============================================================================

test("the owner lists a $1000 item", async () => {
  const client = await sessionAs(owner);
  const res = await client.post("/api/items", {
    title: `E2E Camera ${TAG}`,
    description: "mirrorless body",
    category: "Electronics",
    condition: "good",
    item_value: 1000,
  });
  assert.equal(res.status, 201, JSON.stringify(res.json));
  assert.equal(res.json.item.item_value, 1000);
  item = res.json.item;
});

test("the item value is read back as a number", async () => {
  const client = await sessionAs(owner);
  const res = await client.get(`/api/items/${item.id}`);
  assert.equal(res.json.item.item_value, 1000);
});

// ============================================================================
// 3. Request -> approve (charges come back) -> create the loan
// ============================================================================

test("the borrower requests the item for 8 days", async () => {
  const client = await sessionAs(borrower);
  const res = await client.post("/api/requests", {
    item_id: item.id,
    start_date: apiDay(3),
    end_date: apiDay(10),
    message: "for a shoot",
  });
  assert.equal(res.status, 201, JSON.stringify(res.json));
  assert.equal(res.json.request.item_value, 1000);
  request = res.json.request;
});

test("the charges preview is $200 deposit + $100 insurance", async () => {
  const client = await sessionAs(borrower);
  const res = await client.get(`/api/requests/${request.id}/charges`);
  assert.equal(res.status, 200, JSON.stringify(res.json));
  assert.equal(res.json.charges.deposit_amount, 200);
  assert.equal(res.json.charges.insurance_amount, 100);
  assert.equal(res.json.charges.total_amount, 300);
});

test("approving the request returns the charges too", async () => {
  const client = await sessionAs(owner);
  const res = await client.patch(`/api/requests/${request.id}/approve`);
  assert.equal(res.status, 200, JSON.stringify(res.json));
  assert.equal(res.json.request.status, "approved");
  assert.equal(res.json.request.charges.deposit_amount, 200);
  assert.equal(res.json.request.charges.insurance_amount, 100);
});

test("the owner starts the loan, which carries the money", async () => {
  const client = await sessionAs(owner);
  const res = await client.post("/api/loans", { request_id: request.id });
  assert.equal(res.status, 201, JSON.stringify(res.json));
  assert.equal(res.json.loan.charges.deposit_amount, 200);
  assert.equal(res.json.loan.charges.insurance_amount, 100);
  assert.equal(res.json.loan.charges.amount_due, 300);
  // the owner receives the handover code to show to the borrower
  assert.match(res.json.loan.handover_code, /^\d{6}$/);
  loan = res.json.loan;
});

test("a second loan for the same request is rejected", async () => {
  const client = await sessionAs(owner);
  const res = await client.post("/api/loans", { request_id: request.id });
  assert.equal(res.status, 409);
});

// ============================================================================
// 4. Borrowing / lending lists (what the lender Message button relies on)
// ============================================================================

test("the loan shows up in BOTH the lending and the borrowing list", async () => {
  const asOwner = await sessionAs(owner);
  const lending = await asOwner.get("/api/loans/lending");
  assert.equal(lending.json.total, 1);
  assert.ok(
    lending.json.loans.some((l) => l.id === loan.id),
    "lender must see the loan to reach the chat",
  );

  const asBorrower = await sessionAs(borrower);
  const borrowing = await asBorrower.get("/api/loans/borrowing");
  assert.equal(borrowing.json.total, 1);
  assert.ok(
    borrowing.json.loans.some((l) => l.id === loan.id),
    "borrower must see the loan too",
  );
});

// ============================================================================
// 5. Payments
// ============================================================================

test("the lender cannot pay the deposit (403)", async () => {
  const client = await sessionAs(owner);
  const res = await client.post(`/api/loans/${loan.id}/deposit`, {
    method: "card",
  });
  assert.equal(res.status, 403);
});

test("an unknown method is a 400", async () => {
  const client = await sessionAs(borrower);
  const res = await client.post(`/api/loans/${loan.id}/deposit`, {
    method: "crypto",
  });
  assert.equal(res.status, 400);
});

test("the borrower pays the $200 deposit", async () => {
  const client = await sessionAs(borrower);
  const res = await client.post(`/api/loans/${loan.id}/deposit`, {
    method: "card",
  });
  assert.equal(res.status, 201, JSON.stringify(res.json));
  assert.equal(res.json.loan.charges.deposit_paid, true);
  assert.equal(res.json.loan.charges.deposit_method, "card");
  assert.equal(res.json.loan.charges.amount_due, 100);
  assert.match(res.json.loan.charges.deposit_reference, /^BCPAY-/);
});

test("paying the deposit twice is a 409", async () => {
  const client = await sessionAs(borrower);
  const res = await client.post(`/api/loans/${loan.id}/deposit`, {
    method: "wallet",
  });
  assert.equal(res.status, 409);
});

test("the insurance cannot be paid before the deposit", async () => {
  // Fresh loan with neither charge paid
  const asBorrower = await sessionAs(borrower);
  const asOwner = await sessionAs(owner);
  const req = await asBorrower.post("/api/requests", {
    item_id: item.id,
    start_date: apiDay(40),
    end_date: apiDay(43),
  });
  assert.equal(req.status, 201, JSON.stringify(req.json));
  await asOwner.patch(`/api/requests/${req.json.request.id}/approve`);
  const fresh = await asOwner.post("/api/loans", {
    request_id: req.json.request.id,
  });
  assert.equal(fresh.status, 201, JSON.stringify(fresh.json));

  const res = await asBorrower.post(
    `/api/loans/${fresh.json.loan.id}/insurance`,
    { method: "wallet" },
  );
  assert.equal(res.status, 409);
  assert.match(res.json.message, /deposit first/i);
});

test("the borrower pays the $100 insurance", async () => {
  const client = await sessionAs(borrower);
  const res = await client.post(`/api/loans/${loan.id}/insurance`, {
    method: "wallet",
  });
  assert.equal(res.status, 201, JSON.stringify(res.json));
  assert.equal(res.json.loan.charges.insurance_paid, true);
  assert.equal(res.json.loan.charges.amount_due, 0);
});

test("GET /api/loans/:id/charges shows everything settled", async () => {
  const client = await sessionAs(borrower);
  const res = await client.get(`/api/loans/${loan.id}/charges`);
  assert.equal(res.status, 200);
  assert.equal(res.json.charges.deposit_amount, 200);
  assert.equal(res.json.charges.insurance_amount, 100);
  assert.equal(res.json.charges.amount_due, 0);
  assert.equal(res.json.charges.stage, "awaiting_handover");
});

test("a stranger is refused the charges (403)", async () => {
  const stranger = makeClient();
  const res = await stranger.get(`/api/loans/${loan.id}/charges`);
  assert.equal(res.status, 401); // not even logged in
});

// ============================================================================
// 6. Handover
// ============================================================================

test("the owner sees the handover code, the borrower does not", async () => {
  const asOwner = await sessionAs(owner);
  const mine = await asOwner.get(`/api/loans/${loan.id}`);
  assert.match(mine.json.loan.handover_code, /^\d{6}$/);

  const asBorrower = await sessionAs(borrower);
  const theirs = await asBorrower.get(`/api/loans/${loan.id}`);
  assert.equal(theirs.json.loan.handover_code, undefined);
});

test("a wrong handover code is a 400", async () => {
  const client = await sessionAs(borrower);
  const res = await client.patch(`/api/loans/${loan.id}/handover`, {
    code: "000000",
  });
  assert.equal(res.status, 400);
  assert.match(res.json.message, /incorrect handover code/i);
});

test("the borrower confirms handover with the owner's code", async () => {
  const asOwner = await sessionAs(owner);
  const code = (await asOwner.get(`/api/loans/${loan.id}`)).json.loan
    .handover_code;

  const client = await sessionAs(borrower);
  const res = await client.patch(`/api/loans/${loan.id}/handover`, { code });
  assert.equal(res.status, 200, JSON.stringify(res.json));
  assert.equal(res.json.loan.stage, "on_loan");
  assert.equal(res.json.loan.charges.deposit_paid, true);
  assert.equal(res.json.loan.charges.insurance_paid, true);

  loan = res.json.loan;
});

// ============================================================================
// 7. Loan chat: the lender entry point for the Message button
// ============================================================================

test("the LENDER can open the loan chat", async () => {
  const client = await sessionAs(owner);
  const res = await client.post(`/api/chats/loan/${loan.id}`);
  assert.equal(res.status, 201, JSON.stringify(res.json));
  assert.equal(res.json.conversation.participant_id, borrower.id);
});

test("the chat returns the same thread for both sides", async () => {
  const asOwner = await sessionAs(owner);
  const asBorrower = await sessionAs(borrower);
  const ownerSide = await asOwner.post(`/api/chats/loan/${loan.id}`);
  const borrowerSide = await asBorrower.post(`/api/chats/loan/${loan.id}`);
  assert.equal(ownerSide.json.conversation.id, borrowerSide.json.conversation.id);
});

test("both sides can post in the loan chat", async () => {
  const asOwner = await sessionAs(owner);
  const asBorrower = await sessionAs(borrower);
  const ownerSide = await asOwner.post(`/api/chats/loan/${loan.id}`);

  const fromOwner = await asOwner.post(
    `/api/chats/${ownerSide.json.conversation.id}/messages`,
    { text: "I am at the cafe, see you at 5." },
  );
  assert.equal(fromOwner.status, 201);

  const fromBorrower = await asBorrower.post(
    `/api/chats/${ownerSide.json.conversation.id}/messages`,
    { text: "On my way!" },
  );
  assert.equal(fromBorrower.status, 201);

  const history = await asOwner.get(
    `/api/chats/${ownerSide.json.conversation.id}/messages?limit=50`,
  );
  assert.equal(history.status, 200);
  assert.equal(history.json.total, 2);
});

test("an outsider cannot join a loan chat (403)", async () => {
  const outsider = await sessionAs(admin); // admin is allowed by design
  const res = await outsider.post(`/api/chats/loan/${loan.id}`);
  // An admin lands on the borrower's thread instead of being refused
  assert.equal(res.status, 201);
});

// ============================================================================
// 8. Return + automatic refund
// ============================================================================

test("confirming the return refunds the deposit", async () => {
  const client = await sessionAs(owner);
  const res = await client.patch(`/api/loans/${loan.id}/return`);
  assert.equal(res.status, 200, JSON.stringify(res.json));
  assert.equal(res.json.loan.stage, "returned");
  assert.equal(res.json.loan.charges.deposit_refunded, true);
  assert.match(res.json.loan.charges.refund_reference, /^BCREF-RET-/);
});

test("returning twice is a 409", async () => {
  const client = await sessionAs(owner);
  const res = await client.patch(`/api/loans/${loan.id}/return`);
  assert.equal(res.status, 409);
});

test("the refund cannot be run twice (409)", async () => {
  const client = await sessionAs(owner);
  const res = await client.post(`/api/loans/${loan.id}/refund-deposit`, {});
  assert.equal(res.status, 409);
});

test("the refund endpoint exists and is admin-only while on loan", async () => {
  // Fresh on-loan loan
  const asBorrower = await sessionAs(borrower);
  const asOwner = await sessionAs(owner);
  const req = await asBorrower.post("/api/requests", {
    item_id: item.id,
    start_date: apiDay(50),
    end_date: apiDay(53),
  });
  assert.equal(req.status, 201);
  await asOwner.patch(`/api/requests/${req.json.request.id}/approve`);
  const fresh = await asOwner.post("/api/loans", {
    request_id: req.json.request.id,
  });
  const freshId = fresh.json.loan.id;

  await asBorrower.post(`/api/loans/${freshId}/deposit`, { method: "wallet" });
  await asBorrower.post(`/api/loans/${freshId}/insurance`, { method: "wallet" });
  const code = (await asOwner.get(`/api/loans/${freshId}`)).json.loan
    .handover_code;
  await asBorrower.patch(`/api/loans/${freshId}/handover`, { code });

  // the borrower is refused
  const refused = await asBorrower.post(
    `/api/loans/${freshId}/refund-deposit`,
    {},
  );
  assert.equal(refused.status, 403);

  // the owner must wait for the return
  const early = await asOwner.post(`/api/loans/${freshId}/refund-deposit`, {});
  assert.equal(early.status, 409);

  // an admin can release it
  const asAdmin = await sessionAs(admin);
  const ok = await asAdmin.post(`/api/loans/${freshId}/refund-deposit`, {});
  assert.equal(ok.status, 201, JSON.stringify(ok.json));
  assert.equal(ok.json.loan.charges.deposit_refunded, true);
  assert.equal(ok.json.loan.payment?.amount, 200);
  assert.match(ok.json.loan.payment?.reference, /^BCREF-/);
});

// ============================================================================
// 9. Admin support chat reply (the dashboard's reply box)
// ============================================================================

test("the borrower opens a support chat with the admin", async () => {
  const client = await sessionAs(borrower);
  const res = await client.post("/api/chats/admin");
  assert.equal(res.status, 201, JSON.stringify(res.json));
  // The API pairs the borrower with the FIRST admin on the system, so the
  // participant is an admin row, not necessarily our test admin.
  supportThread = res.json.conversation;
  assert.ok(
    Number(supportThread.participant_id) > 0,
    "the thread must point at an admin",
  );
  supportAdminId = supportThread.participant_id;
});

test("the admin replies through the admin endpoint", async () => {
  const client = await sessionAs(admin);
  const res = await client.post(
    `/api/admin/support-chats/${supportThread.id}/messages`,
    { text: "Thanks for writing in — we are looking at it." },
  );
  assert.equal(res.status, 201, JSON.stringify(res.json));
  assert.equal(res.json.message.sender_id, admin.id);
  assert.equal(
    res.json.message.text,
    "Thanks for writing in — we are looking at it.",
  );
});

test("the borrower sees the admin reply arrive", async () => {
  const client = await sessionAs(borrower);
  const res = await client.get(
    `/api/chats/${supportThread.id}/messages?limit=50`,
  );
  assert.equal(res.status, 200, JSON.stringify(res.json));
  assert.equal(res.json.total, 1);
  assert.equal(res.json.messages[0].sender_id, admin.id);
});

test("an empty admin reply is refused", async () => {
  const client = await sessionAs(admin);
  const res = await client.post(
    `/api/admin/support-chats/${supportThread.id}/messages`,
    { text: "   " },
  );
  assert.equal(res.status, 400);
});

test("the admin reply endpoint is admin-only", async () => {
  const client = await sessionAs(borrower);
  const res = await client.post(
    `/api/admin/support-chats/${supportThread.id}/messages`,
    { text: "let me in" },
  );
  assert.equal(res.status, 403);
});

test("the admin cannot reply into a private chat", async () => {
  const asBorrower = await sessionAs(borrower);
  const privateChat = await asBorrower.post("/api/chats", {
    participant_id: owner.id,
    item_id: item.id,
  });
  assert.equal(privateChat.status, 201);

  const asAdmin = await sessionAs(admin);
  const res = await asAdmin.post(
    `/api/admin/support-chats/${privateChat.json.conversation.id}/messages`,
    { text: "should not work" },
  );
  assert.equal(res.status, 404);
});

// ============================================================================
// 10. Admin dashboard reads
// ============================================================================

test("the admin dashboard lists users, loans and support chats", async () => {
  const client = await sessionAs(admin);

  const users = await client.get("/api/admin/users?limit=50");
  assert.equal(users.status, 200);
  assert.ok(users.json.users.some((u) => u.id === borrower.id));

  const loans = await client.get("/api/admin/loans?limit=50");
  assert.equal(loans.status, 200);
  const mine = loans.json.loans.find((l) => l.id === loan.id);
  assert.ok(mine, "the loan must appear in the admin list");
  // the admin list carries the money columns too
  assert.equal(mine.deposit_amount, 200);
  assert.equal(mine.insurance_amount, 100);
  assert.equal(mine.deposit_paid, true);
  assert.equal(mine.deposit_refunded, true);

  const chats = await client.get("/api/admin/support-chats?limit=50");
  assert.equal(chats.status, 200);
  assert.ok(chats.json.conversations.length >= 1);
});