/**
 * BorrowCircle — eSewa Intent, wallet balance deduction/refund, and handover payment gate tests.
 */
const { test, before, after } = require("node:test");
const assert = require("node:assert/strict");
const bcrypt = require("bcryptjs");
const crypto = require("crypto");

const User = require("../src/models/user.models");
const Item = require("../src/models/items.model");
const Loan = require("../src/models/loan.models");
const LoanService = require("../src/services/loan.services");
const RequestService = require("../src/services/borrowRequest.services");
const EsewaService = require("../src/services/esewa.service");
const { pool } = require("../src/config/db.config");
const { purgeTestData } = require("./helpers/purge");

const TAG = crypto.randomBytes(4).toString("hex");
const PASSWORD_HASH = bcrypt.hashSync("Test1234!", 10);

const apiDay = (n) => {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
};

let owner, borrower, poorBorrower, item;

before(async () => {
  [owner, borrower, poorBorrower] = await Promise.all([
    User.create({
      full_name: `T Esewa Owner ${TAG}`,
      email: `esewa_owner_${TAG}@study.beds.ac.uk`,
      password: PASSWORD_HASH,
    }),
    User.create({
      full_name: `T Esewa Borrower ${TAG}`,
      email: `esewa_borrower_${TAG}@study.beds.ac.uk`,
      password: PASSWORD_HASH,
    }),
    User.create({
      full_name: `T Poor Borrower ${TAG}`,
      email: `poor_${TAG}@study.beds.ac.uk`,
      password: PASSWORD_HASH,
    }),
  ]);

  await pool.query(`UPDATE users SET wallet_balance = 5000.00 WHERE id = ?`, [
    borrower.id,
  ]);
  await pool.query(`UPDATE users SET wallet_balance = 10.00 WHERE id = ?`, [
    poorBorrower.id,
  ]);

  // 1000 value, per_day_charge 50 -> 4 days => deposit 200, insurance 50, rent 200
  item = await Item.create({
    title: `T Drone ${TAG}`,
    description: "test drone",
    condition: "good",
    owner_id: owner.id,
    item_value: 1000,
    per_day_charge: 50,
  });
});

after(async () => {
  await purgeTestData({ tag: TAG });
});

let loanSeq = 0;
const makeApprovedLoan = async (who, offsetDays) => {
  loanSeq += 1;
  const freshItem = await Item.create({
    title: `T Drone ${TAG} ${loanSeq}`,
    description: "test drone",
    condition: "good",
    owner_id: owner.id,
    item_value: 1000,
    per_day_charge: 50,
  });
  const req = (
    await RequestService.createRequest(who, {
      item_id: freshItem.id,
      start_date: apiDay(offsetDays),
      end_date: apiDay(offsetDays + 3),
    })
  ).request;
  await RequestService.approveRequest(req.id, owner);
  return LoanService.createLoan(owner, { request_id: req.id });
};

test("eSewa signature signs and verifies fields correctly", () => {
  const payload = {
    product_code: "INTENT",
    amount: 200,
    transaction_uuid: `txn-${TAG}-1`,
    signed_field_names: "product_code,amount,transaction_uuid",
  };
  payload.signature = EsewaService.signFields(
    payload,
    payload.signed_field_names,
  );
  assert.equal(EsewaService.verifySignature(payload), true);
  assert.equal(
    EsewaService.verifySignature({ ...payload, amount: 999 }),
    false,
  );
});

test("handover refuses when deposit, insurance, or rent is unpaid (409)", async () => {
  const loan = await makeApprovedLoan(borrower, 5);
  const full = await Loan.findById(loan.id);

  // Nothing paid yet
  await assert.rejects(
    () => LoanService.handoverLoan(loan.id, owner, { code: full.handover_code }),
    (e) =>
      e.statusCode === 409 &&
      /deposit.*insurance.*rent/i.test(e.message),
  );

  // Pay deposit only
  await LoanService.payDeposit(loan.id, borrower, { method: "wallet" });
  await assert.rejects(
    () => LoanService.handoverLoan(loan.id, owner, { code: full.handover_code }),
    (e) =>
      e.statusCode === 409 &&
      /insurance/i.test(e.message) &&
      /rent/i.test(e.message),
  );

  // Pay insurance, leave rent unpaid
  await LoanService.payInsurance(loan.id, borrower, { method: "wallet" });
  await assert.rejects(
    () => LoanService.handoverLoan(loan.id, owner, { code: full.handover_code }),
    (e) => e.statusCode === 409 && /rent/i.test(e.message),
  );

  // Pay rent, now handover succeeds
  await LoanService.payRental(loan.id, borrower, { method: "wallet" });
  const handed = await LoanService.handoverLoan(loan.id, owner, {
    code: full.handover_code,
  });
  assert.equal(handed.stage, "on_loan");
});

test("wallet payments deduct wallet_balance and returning refunds deposit to wallet", async () => {
  await pool.query(`UPDATE users SET wallet_balance = 1000.00 WHERE id = ?`, [
    borrower.id,
  ]);
  const loan = await makeApprovedLoan(borrower, 15);
  const full = await Loan.findById(loan.id);

  await LoanService.payDeposit(loan.id, borrower, { method: "wallet" });
  let u = await User.findById(borrower.id);
  assert.equal(Number(u.wallet_balance), 800);

  await LoanService.payInsurance(loan.id, borrower, { method: "wallet" });
  u = await User.findById(borrower.id);
  assert.equal(Number(u.wallet_balance), 750);

  await LoanService.payRental(loan.id, borrower, { method: "wallet" });
  u = await User.findById(borrower.id);
  assert.equal(Number(u.wallet_balance), 550);

  await LoanService.handoverLoan(loan.id, owner, { code: full.handover_code });
  const returned = await LoanService.returnLoan(loan.id, owner);
  assert.equal(returned.charges.deposit_refunded, true);

  u = await User.findById(borrower.id);
  assert.equal(Number(u.wallet_balance), 750);
});

test("wallet payment rejects with 409 when balance is insufficient", async () => {
  const loan = await makeApprovedLoan(poorBorrower, 25);
  await assert.rejects(
    () => LoanService.payDeposit(loan.id, poorBorrower, { method: "wallet" }),
    (e) => e.statusCode === 409 && /insufficient.*wallet balance/i.test(e.message),
  );
});

test("eSewa Intent initiate, verify, and cancel work for deposit, insurance, and rental without deducting wallet", async () => {
  await pool.query(`UPDATE users SET wallet_balance = 500.00 WHERE id = ?`, [
    borrower.id,
  ]);
  const loan = await makeApprovedLoan(borrower, 35);

  const depInit = await LoanService.initiateEsewa(loan.id, borrower, {
    kind: "deposit",
  });
  assert.equal(depInit.product_code, "INTENT");
  assert.ok(depInit.booking_id);
  assert.ok(depInit.deeplink);

  const depPaid = await LoanService.verifyEsewa(loan.id, borrower, {
    kind: "deposit",
    booking_id: depInit.booking_id,
    correlation_id: depInit.correlation_id,
    transaction_uuid: depInit.transaction_uuid,
    allow_test_confirm: true,
  });
  assert.equal(depPaid.charges.deposit_paid, true);
  assert.equal(depPaid.charges.deposit_method, "esewa");

  const insInit = await LoanService.initiateEsewa(loan.id, borrower, {
    kind: "insurance",
  });
  const insPaid = await LoanService.verifyEsewa(loan.id, borrower, {
    kind: "insurance",
    booking_id: insInit.booking_id,
    correlation_id: insInit.correlation_id,
    transaction_uuid: insInit.transaction_uuid,
    allow_test_confirm: true,
  });
  assert.equal(insPaid.charges.insurance_paid, true);
  assert.equal(insPaid.charges.insurance_method, "esewa");

  const rentInit = await LoanService.initiateEsewa(loan.id, borrower, {
    kind: "rental",
  });
  // Test cancelling a booking cleanly (e.g. demo booking)
  const cancelRes = await LoanService.cancelEsewa(loan.id, borrower, {
    booking_id: `DEMO-${Buffer.from(rentInit.transaction_uuid).toString("base64")}`,
  });
  assert.equal(cancelRes.data.status, "CANCELED");

  const rentPaid = await LoanService.verifyEsewa(loan.id, borrower, {
    kind: "rental",
    booking_id: rentInit.booking_id,
    correlation_id: rentInit.correlation_id,
    transaction_uuid: rentInit.transaction_uuid,
    allow_test_confirm: true,
  });
  assert.equal(rentPaid.charges.rental_paid, true);
  assert.equal(rentPaid.charges.rental_method, "esewa");

  const u = await User.findById(borrower.id);
  assert.equal(Number(u.wallet_balance), 500);
});
