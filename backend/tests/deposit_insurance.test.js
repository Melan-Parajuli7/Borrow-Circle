/**
 * BorrowCircle — deposit & insurance integration tests.
 *
 * Runs the REAL services against the REAL database (no mocks), so it proves
 * the whole flow end to end:
 *
 *   request -> approve (charges calculated) -> loan created with charges
 *   -> deposit paid -> insurance paid -> handover -> return -> refund
 *
 * Every run creates its own rows and deletes them again in `after`, so the
 * suite can be executed as often as you like against a live database:
 *
 *   node --test tests/deposit_insurance.test.js
 */
const { test, before, after } = require("node:test");
const assert = require("node:assert/strict");
const bcrypt = require("bcryptjs");
const crypto = require("crypto");

const User = require("../src/models/user.models");
const Item = require("../src/models/items.model");
const Loan = require("../src/models/loan.models");
const Chat = require("../src/models/chat.models");
const LoanService = require("../src/services/loan.services");
const RequestService = require("../src/services/borrowRequest.services");
const ChatService = require("../src/services/chat.services");
const AdminService = require("../src/services/admin.services");
const { pool } = require("../src/config/db.config");
const { purgeTestData } = require("./helpers/purge");

// Unique per run, so concurrent runs never collide
const TAG = crypto.randomBytes(4).toString("hex");
const PASSWORD_HASH = bcrypt.hashSync("Test1234!", 10);

const apiDay = (n) => {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
};

let owner, borrower, admin, item, request;

// ---------------------------------------------------------------- test setup

before(async () => {
  [owner, borrower, admin] = await Promise.all([
    User.create({
      full_name: `T Owner ${TAG}`,
      email: `owner_${TAG}@study.beds.ac.uk`,
      password: PASSWORD_HASH,
    }),
    User.create({
      full_name: `T Borrower ${TAG}`,
      email: `borrower_${TAG}@study.beds.ac.uk`,
      password: PASSWORD_HASH,
    }),
    User.create({
      full_name: `T Admin ${TAG}`,
      email: `admin_${TAG}@study.beds.ac.uk`,
      password: PASSWORD_HASH,
    }),
  ]);
  await pool.query(`UPDATE users SET role='admin' WHERE id = ?`, [admin.id]);

  // A 1000 item borrowed for 8 days:
  //   deposit   = 20% of 1000          = 200
  //   insurance = 5% of 1000 x 2 weeks = 100
  item = await Item.create({
    title: `T Camera ${TAG}`,
    description: "test item",
    condition: "good",
    owner_id: owner.id,
    item_value: 1000,
  });

  request = (await RequestService.createRequest(borrower, {
    item_id: item.id,
    start_date: apiDay(3),
    end_date: apiDay(10), // 8 calendar days, both ends included
    message: "for a shoot",
  })).request;
});

after(async () => {
  // Scoped to this run's tag so it cannot touch another test file's rows while
  // `node --test tests/*.test.js` runs them in parallel. Everything the tests
  // make — the spare items, the "stranger", the zero-value item — carries the
  // same tag, so they are all covered.
  await purgeTestData({ tag: TAG });
});

// Id of the one loan created by the "approve + create" tests below
const loanId = async () => (await Loan.findByRequestId(request.id)).id;

// Extra helper rows for scenes that need a completely separate loan.
// A fresh item keeps these runs independent of the main loan's state.
let SECOND_LOAN_COUNT = 0;
const makeSecondLoan = async () => {
  SECOND_LOAN_COUNT += 1;
  const fresh = await Item.create({
    title: `T Spare ${TAG} ${SECOND_LOAN_COUNT}`,
    condition: "good",
    owner_id: owner.id,
    item_value: 1000,
  });
  const offset = 40 + SECOND_LOAN_COUNT * 10;
  const secondRequest = (
    await RequestService.createRequest(borrower, {
      item_id: fresh.id,
      start_date: apiDay(offset),
      end_date: apiDay(offset + 3),
    })
  ).request;
  await RequestService.approveRequest(secondRequest.id, owner);
  const loan = await LoanService.createLoan(owner, {
    request_id: secondRequest.id,
  });
  return loan.id;
};

// ============================================================================
// 1. The calculator (pure business rules)
// ============================================================================

test("deposit is 20% of the item value", () => {
  assert.equal(LoanService.calculateDepositAndInsurance(1000, 8).deposit_amount, 200);
  assert.equal(LoanService.calculateDepositAndInsurance(250, 8).deposit_amount, 50);
});

test("insurance is 5% of the value per week, rounded up to whole weeks", () => {
  assert.equal(LoanService.calculateDepositAndInsurance(1000, 8).insurance_amount, 100); // 2 weeks
  assert.equal(LoanService.calculateDepositAndInsurance(1000, 1).insurance_amount, 50); // 1 day = 1 week
  assert.equal(LoanService.calculateDepositAndInsurance(1000, 15).insurance_amount, 150); // 3 weeks (2 weeks + 1 day rounds up)
  assert.equal(LoanService.calculateDepositAndInsurance(1000, 14).insurance_amount, 100); // 2 weeks
});

test("a zero-value item costs nothing to borrow", () => {
  const c = LoanService.calculateDepositAndInsurance(0, 30);
  assert.equal(c.deposit_amount, 0);
  assert.equal(c.insurance_amount, 0);
  assert.equal(c.total_amount, 0);
});

test("money always comes back with two decimals", () => {
  const c = LoanService.calculateDepositAndInsurance(36.68, 8);
  assert.equal(c.deposit_amount, 7.34);
  assert.equal(c.insurance_amount, 3.67);
  assert.equal(c.total_amount, 11.01);
});

// ============================================================================
// 2. The quote the borrower sees BEFORE a loan exists
// ============================================================================

test("quoteRequest returns the numbers and no payment state yet", async () => {
  const quote = await LoanService.quoteRequest(request.id, borrower);
  assert.equal(quote.deposit_amount, 200);
  assert.equal(quote.insurance_amount, 100);
  assert.equal(quote.total_amount, 300);
  assert.equal(quote.item_id, item.id);
  assert.equal(quote.deposit_paid, false);
  assert.equal(quote.insurance_paid, false);
  assert.equal(quote.amount_due, 300);
});

test("approveRequest returns the charges with the approval", async () => {
  const approved = await RequestService.approveRequest(request.id, owner);
  assert.equal(approved.status, "approved");
  assert.equal(approved.charges.deposit_amount, 200);
  assert.equal(approved.charges.insurance_amount, 100);
  assert.equal(approved.item_value, 1000);
});

test("quoteRequest hides the numbers from strangers (403)", async () => {
  const stranger = await User.create({
    full_name: `T Stranger ${TAG}`,
    email: `stranger_${TAG}@study.beds.ac.uk`,
    password: PASSWORD_HASH,
  });
  await assert.rejects(
    () => LoanService.quoteRequest(request.id, stranger),
    (e) => e.statusCode === 403,
  );
  await pool.query(`DELETE FROM users WHERE id = ?`, [stranger.id]);
});

// ============================================================================
// 3. Creating the loan carries the charges
// ============================================================================

test("createLoan stores the deposit and the insurance on the loan", async () => {
  const loan = await LoanService.createLoan(owner, { request_id: request.id });
  assert.ok(loan.id);
  assert.equal(loan.charges.deposit_amount, 200);
  assert.equal(loan.charges.insurance_amount, 100);
  assert.equal(loan.charges.deposit_paid, false);
  assert.equal(loan.charges.insurance_paid, false);
  assert.equal(loan.charges.amount_due, 300);
  // The owner NEVER receives the handover code
  assert.equal(loan.handover_code, undefined);
});

test("createLoan is rejected for a second loan on the same request", async () => {
  await assert.rejects(
    () => LoanService.createLoan(owner, { request_id: request.id }),
    (e) => e.statusCode === 409,
  );
});

test("getCharges shows the owner what the borrower still owes", async () => {
  const charges = await LoanService.getCharges(await loanId(), owner);
  assert.equal(charges.deposit_amount, 200);
  assert.equal(charges.deposit_paid, false);
  assert.equal(charges.amount_due, 300);
  assert.equal(charges.stage, "awaiting_handover");
});

// ============================================================================
// 4. Paying the deposit
// ============================================================================

test("only the borrower may pay the deposit", async () => {
  await assert.rejects(
    async () => LoanService.payDeposit(await loanId(), owner, { method: "card" }),
    (e) => e.statusCode === 403,
  );
});

test("an unknown payment method is a 400", async () => {
  await assert.rejects(
    async () => LoanService.payDeposit(await loanId(), borrower, { method: "crypto" }),
    (e) => e.statusCode === 400,
  );
});

test("the borrower pays the deposit, the insurance stays outstanding", async () => {
  const paid = await LoanService.payDeposit(await loanId(), borrower, {
    method: "card",
  });
  assert.equal(paid.charges.deposit_paid, true);
  assert.equal(paid.charges.deposit_method, "card");
  assert.equal(paid.charges.amount_due, 100);
  assert.equal(paid.payment.kind, "deposit");
  assert.equal(paid.payment.amount, 200);
  assert.match(paid.payment.reference, /^BCPAY-/);
});

test("paying the deposit twice is a 409", async () => {
  await assert.rejects(
    async () => LoanService.payDeposit(await loanId(), borrower, { method: "wallet" }),
    (e) => e.statusCode === 409,
  );
});

// ============================================================================
// 5. Paying the insurance
// ============================================================================

test("insurance cannot be paid before the deposit", async () => {
  const loanId = await makeSecondLoan();
  await assert.rejects(
    () => LoanService.payInsurance(loanId, borrower, { method: "wallet" }),
    (e) => e.statusCode === 409,
  );

  // Put the deposit down first, then the premium goes through
  await LoanService.payDeposit(loanId, borrower, { method: "wallet" });
  const paid = await LoanService.payInsurance(loanId, borrower, { method: "bank" });
  assert.equal(paid.charges.insurance_paid, true);
  assert.equal(paid.charges.insurance_method, "bank");
  assert.equal(paid.charges.amount_due, 0);
  assert.equal(paid.payment.kind, "insurance");
});

test("the borrower pays the insurance on the main loan", async () => {
  const paid = await LoanService.payInsurance(await loanId(), borrower, {
    method: "wallet",
  });
  assert.equal(paid.charges.insurance_paid, true);
  assert.equal(paid.charges.amount_due, 0);
});

// ============================================================================
// 6. Handover
// ============================================================================

test("both sides of the loan can open the loan chat", async () => {
  const asOwner = await ChatService.startLoanConversation(owner, await loanId());
  const asBorrower = await ChatService.startLoanConversation(borrower, await loanId());
  assert.equal(asOwner.id, asBorrower.id); // same thread, two entry points
  assert.equal(asOwner.participant_id, borrower.id);
  assert.equal(asBorrower.participant_id, owner.id);
});

test("handover with the right code starts the loan", async () => {
  const id = await loanId();
  const full = await Loan.findById(id);
  const handed = await LoanService.handoverLoan(id, owner, {
    code: full.handover_code,
  });
  assert.equal(handed.stage, "on_loan");
  assert.equal(handed.charges.deposit_paid, true);
  assert.equal(handed.charges.insurance_paid, true);
  assert.equal(handed.handover_code, undefined);
});

test("handover with a wrong code is refused", async () => {
  const loanId = await makeSecondLoan();
  await LoanService.payDeposit(loanId, borrower, { method: "wallet" });
  await LoanService.payInsurance(loanId, borrower, { method: "wallet" });
  await assert.rejects(
    () => LoanService.handoverLoan(loanId, owner, { code: "000000" }),
    (e) => e.statusCode === 400 && /incorrect handover code/i.test(e.message),
  );
});

// ============================================================================
// 7. Return and the automatic deposit refund
// ============================================================================

test("returning the loan refunds the deposit automatically", async () => {
  const returned = await LoanService.returnLoan(await loanId(), owner);
  assert.equal(returned.stage, "returned");
  assert.equal(returned.charges.deposit_refunded, true);
  assert.equal(returned.charges.amount_due, 0);
  assert.match(returned.charges.refund_reference, /^BCREF-RET-/);
});

test("an already refunded deposit cannot be refunded again", async () => {
  await assert.rejects(
    async () => LoanService.refundDeposit(await loanId(), owner, {}),
    (e) => e.statusCode === 409,
  );
});

test("a loan with no deposit has nothing to refund", async () => {
  const loanId = await makeSecondLoan();
  await assert.rejects(
    () => LoanService.refundDeposit(loanId, owner, {}),
    (e) => e.statusCode === 409 && /no deposit was paid/i.test(e.message),
  );
});

test("only the owner or an admin may refund the deposit", async () => {
  const loanId = await makeSecondLoan();
  await LoanService.payDeposit(loanId, borrower, { method: "wallet" });
  await LoanService.payInsurance(loanId, borrower, { method: "wallet" });
  await LoanService.handoverLoan(
    loanId,
    owner,
    { code: (await Loan.findById(loanId)).handover_code },
  );

  await assert.rejects(
    () => LoanService.refundDeposit(loanId, borrower, {}),
    (e) => e.statusCode === 403,
  );
  // The owner must wait for the return to be confirmed
  await assert.rejects(
    () => LoanService.refundDeposit(loanId, owner, {}),
    (e) => e.statusCode === 409,
  );
  // An admin can release it early (re-read so the promoted role is present)
  const adminUser = await User.findById(admin.id);
  assert.equal(adminUser.role, "admin");
  const refunded = await LoanService.refundDeposit(loanId, adminUser, {});
  assert.equal(refunded.charges.deposit_refunded, true);
  assert.equal(refunded.payment.amount, 200);
});

// ============================================================================
// 8. Admin replies to support chats
// ============================================================================

test("the admin replies and the borrower sees the message arrive", async () => {
  const thread = await ChatService.startAdminConversation(borrower);
  const before = await ChatService.getMessages(borrower, thread.id, { page: 1, limit: 50 });

  const reply = await AdminService.sendSupportMessage(thread.id, admin, {
    text: "Thanks, we are looking at it.",
  });
  assert.equal(reply.sender_id, admin.id);
  assert.equal(reply.text, "Thanks, we are looking at it.");

  const after = await ChatService.getMessages(borrower, thread.id, { page: 1, limit: 50 });
  assert.equal(after.total, before.total + 1);
  assert.equal(after.messages.at(-1).sender_name, `T Admin ${TAG}`);
});

test("the admin reply raises the borrower's unread badge by one", async () => {
  const thread = await ChatService.startAdminConversation(borrower);
  await ChatService.markRead(borrower, thread.id);
  // getUnreadCount takes the whole user row (it reads user.id internally)
  const before = await ChatService.getUnreadCount(borrower);

  await AdminService.sendSupportMessage(thread.id, admin, { text: "ping" });
  const after = await ChatService.getUnreadCount(borrower);

  assert.equal(after, before + 1);

  // Reading the thread clears it again (the mark-read rule of the chat)
  await ChatService.markRead(borrower, thread.id);
  assert.equal(await ChatService.getUnreadCount(borrower), before);
});

test("the admin cannot reply to a private (item) thread", async () => {
  const itemChat = await ChatService.startConversation(borrower, {
    item_id: item.id,
    participant_id: owner.id,
  });
  await assert.rejects(
    () => AdminService.sendSupportMessage(itemChat.id, admin, { text: "hi" }),
    (e) => e.statusCode === 404,
  );
});

test("an empty admin reply is refused", async () => {
  const thread = await ChatService.startAdminConversation(borrower);
  await assert.rejects(
    () => AdminService.sendSupportMessage(thread.id, admin, { text: "   " }),
    (e) => e.statusCode === 400,
  );
});

// ============================================================================
// 9. Item value drives the numbers
// ============================================================================

test("a zero-value item produces a loan with no charges at all", async () => {
  const cheap = await Item.create({
    title: `T Freebie ${TAG}`,
    condition: "fair",
    owner_id: owner.id,
    item_value: 0,
  });
  const req = (
    await RequestService.createRequest(borrower, {
      item_id: cheap.id,
      start_date: apiDay(40),
      end_date: apiDay(42),
    })
  ).request;
  await RequestService.approveRequest(req.id, owner);
  const loan = await LoanService.createLoan(owner, { request_id: req.id });

  assert.equal(loan.charges.deposit_amount, 0);
  assert.equal(loan.charges.insurance_amount, 0);
  assert.equal(loan.charges.amount_due, 0);

  await pool.query(`DELETE FROM loans WHERE id = ?`, [loan.id]);
  await pool.query(`DELETE FROM borrow_requests WHERE id = ?`, [req.id]);
  await pool.query(`DELETE FROM items WHERE id = ?`, [cheap.id]);
});