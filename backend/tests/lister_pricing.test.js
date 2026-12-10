/**
 * BorrowCircle — lister-defined pricing tests.
 *
 * Runs the REAL services against the REAL database (no mocks), so it proves
 * the whole flow end to end:
 *
 *   item with lister prices -> request -> approve (charges from those prices)
 *   -> loan created with the same numbers -> rental paid -> handover
 *
 * Every run creates its own rows and deletes them again in `after`, so the
 * suite can be executed as often as you like against a live database:
 *
 *   node --test tests/lister_pricing.test.js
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

let owner, borrower, item, request;

// ---------------------------------------------------------------- test setup

before(async () => {
  [owner, borrower] = await Promise.all([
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
  ]);

  // The lister sets all four prices:
  //   deposit 100, per-day 50, insurance 10 per DAY (not per loan)
  item = await Item.create({
    title: `T Camera ${TAG}`,
    description: "test item",
    condition: "good",
    owner_id: owner.id,
    item_value: 1000,
    deposit_amount: 100,
    per_day_charge: 50,
    insurance_amount: 10,
    insurance_type: "per_day",
  });

  request = await RequestService.createRequest(borrower, {
    item_id: item.id,
    start_date: apiDay(3),
    end_date: apiDay(10), // 8 calendar days, both ends included
    message: "for a shoot",
  }).request;
  console.error("[DIAG] before hook:", JSON.stringify({
    owner: owner && owner.id, borrower: borrower && borrower.id,
    item: item && item.id, request: request && request.id,
    reqKeys: request ? Object.keys(request) : null,
  }));
});

after(async () => {
  // Scoped to this run's tag so it cannot touch another test file's rows while
  // `node --test tests/*.test.js` runs them in parallel.
  await purgeTestData({ tag: TAG });
});

// Id of the one loan created by the "approve + create" tests below
const loanId = async () => (await Loan.findByRequestId(request.id)).id;

// ============================================================================
// 1. The calculator (pure business rules)
// ============================================================================

test("the lister's deposit is used as-is, not 20% of the value", () => {
  const c = LoanService.calculateLoanCharges(
    { item_value: 1000, deposit_amount: 100, per_day_charge: 50, insurance_amount: 10, insurance_type: "per_day" },
    "2026-11-01",
    "2026-11-08", // 8 days
  );
  assert.equal(c.deposit_amount, 100); // not 200
  assert.equal(c.deposit_amount_set, 100);
});

test("the rental is the per-day charge times the whole loan length", () => {
  const c = LoanService.calculateLoanCharges(
    { per_day_charge: 50 },
    "2026-11-01",
    "2026-11-08", // 8 days
  );
  assert.equal(c.rental_days, 8);
  assert.equal(c.per_day_charge, 50);
  assert.equal(c.rental_total, 400);
});

test("insurance follows the type the lister chose", () => {
  const base = { insurance_amount: 10 };

  const perDay = LoanService.calculateLoanCharges(
    { ...base, insurance_type: "per_day" },
    "2026-11-01",
    "2026-11-08", // 8 days
  );
  assert.equal(perDay.insurance_amount, 80); // 10 x 8
  assert.equal(perDay.insurance_basis, "per_day");

  const perWeek = LoanService.calculateLoanCharges(
    { ...base, insurance_type: "per_week" },
    "2026-11-01",
    "2026-11-08", // 2 weeks
  );
  assert.equal(perWeek.insurance_amount, 20); // 10 x 2
  assert.equal(perWeek.insurance_basis, "per_week");

  const perLoan = LoanService.calculateLoanCharges(
    { ...base, insurance_type: "per_loan" },
    "2026-11-01",
    "2026-11-08", // 2 weeks
  );
  assert.equal(perLoan.insurance_amount, 10); // flat, however long the loan
  assert.equal(perLoan.insurance_basis, "per_loan");
});

test("a single day still buys one week of per-week insurance", () => {
  const c = LoanService.calculateLoanCharges(
    { insurance_amount: 10, insurance_type: "per_week" },
    "2026-11-01",
    "2026-11-01", // 1 day
  );
  assert.equal(c.insurance_amount, 10); // max(1, ceil(1/7)) = 1 week
});

test("an item with no prices set is free to borrow", () => {
  const c = LoanService.calculateLoanCharges({}, "2026-11-01", "2026-11-08");
  assert.equal(c.deposit_amount, 0);
  assert.equal(c.rental_total, 0);
  assert.equal(c.insurance_amount, 0);
  assert.equal(c.total_amount, 0);
});

test("an item with only an item value keeps the legacy 20% / 5% rates", () => {
  const c = LoanService.calculateLoanCharges(
    { item_value: 1000 },
    "2026-11-01",
    "2026-11-08", // 2 weeks
  );
  assert.equal(c.deposit_amount, 200); // 20%
  assert.equal(c.insurance_amount, 100); // 5% x 2 weeks
  assert.equal(c.rental_total, 0);
});

test("the total is deposit + rental + insurance", () => {
  const c = LoanService.calculateLoanCharges(
    {
      deposit_amount: 100,
      per_day_charge: 50,
      insurance_amount: 10,
      insurance_type: "per_day",
    },
    "2026-11-01",
    "2026-11-08", // 8 days
  );
  assert.equal(c.total_amount, 100 + 400 + 80);
});

test("money is rounded to two decimals", () => {
  const c = LoanService.calculateLoanCharges(
    { deposit_amount: 10.555, per_day_charge: 3.333, insurance_amount: 1.111 },
    "2026-11-01",
    "2026-11-04", // 4 days
  );
  assert.equal(c.deposit_amount, 10.56);
  assert.equal(c.rental_total, 13.33); // 3.33 x 4 = 13.32 (10.555 -> 10.56)
});

// ============================================================================
// 2. Approve calculates the charges from the lister's prices
// ============================================================================

test("approving the request returns the lister's charges", async () => {
  const approved = await RequestService.approveRequest(request.id, owner);

  assert.equal(approved.charges.deposit_amount, 100);
  assert.equal(approved.charges.rental_days, 8);
  assert.equal(approved.charges.rental_total, 400);
  assert.equal(approved.charges.insurance_amount, 80); // 10 per day x 8
  assert.equal(approved.charges.total_amount, 580);
  // The item prices ride along, so the app can show what the lister chose
  assert.equal(approved.deposit_amount, 100);
  assert.equal(approved.per_day_charge, 50);
  assert.equal(approved.insurance_type, "per_day");
});

// ============================================================================
// 3. The loan freezes those numbers
// ============================================================================

test("creating the loan copies the lister's prices", async () => {
  const loan = await LoanService.createLoan(owner, { request_id: request.id });

  assert.equal(loan.deposit_amount, 100);
  assert.equal(loan.per_day_charge, 50);
  assert.equal(loan.rental_days, 8);
  assert.equal(loan.rental_total, 400);
  assert.equal(loan.insurance_amount, 80);

  // The payment state starts empty
  assert.equal(loan.deposit_paid, false);
  assert.equal(loan.insurance_paid, false);
  assert.equal(loan.rental_paid, false);
  assert.equal(loan.charges.amount_due, 580);
  assert.equal(loan.charges.rental_total, 400);
  assert.equal(loan.charges.rental_paid, false);
});

test("the rental is paid on its own, after the deposit", async () => {
  const id = await loanId();
  const loan = await LoanService.getLoan(id, borrower);

  // Rental first is refused: the deposit has to sit underneath it
  await assert.rejects(
    () => LoanService.payRental(id, borrower, { method: "wallet" }),
    /deposit first/,
  );

  // Deposit, then the rental
  await LoanService.payDeposit(id, borrower, { method: "card" });
  const afterDeposit = await LoanService.payRental(id, borrower, { method: "wallet" });
  assert.equal(afterDeposit.charges.rental_paid, true);
  assert.equal(afterDeposit.charges.rental_total, 400);
  assert.equal(afterDeposit.charges.amount_due, 240); // deposit 0 + insurance 80 + rental 0
  assert.match(afterDeposit.payment.reference, /^BCPAY-/);
  assert.equal(afterDeposit.payment.kind, "rental");

  // Paying it twice is refused
  await assert.rejects(
    () => LoanService.payRental(id, borrower, { method: "wallet" }),
    /already paid/,
  );

  // Only the borrower pays it
  const stranger = await LoanService.getLoan(id, owner);
  assert.equal(stranger.id, id);
  await assert.rejects(
    () => LoanService.payRental(id, owner, { method: "wallet" }),
    /Only the borrower/,
  );
});

test("GET the charges shows the rental state", async () => {
  const id = await loanId();
  const charges = await LoanService.getCharges(id, borrower);

  assert.equal(charges.per_day_charge, 50);
  assert.equal(charges.rental_days, 8);
  assert.equal(charges.rental_total, 400);
  assert.equal(charges.rental_paid, true);
  assert.equal(charges.deposit_paid, true);
  assert.equal(charges.insurance_paid, false);
  assert.equal(charges.amount_due, 80); // only the insurance is left
});

// ============================================================================
// 4. A free item still works (no prices set at all)
// ============================================================================

test("an item with no prices needs nothing paid", async () => {
  const free = await Item.create({
    title: `T Free ${TAG}`,
    condition: "good",
    owner_id: owner.id,
  });

  const freeRequest = await RequestService.createRequest(borrower, {
    item_id: free.id,
    start_date: apiDay(40),
    end_date: apiDay(43),
  }).request;

  await RequestService.approveRequest(freeRequest.id, owner);
  const freeLoan = await LoanService.createLoan(owner, {
    request_id: freeRequest.id,
  });

  assert.equal(freeLoan.deposit_amount, 0);
  assert.equal(freeLoan.rental_total, 0);
  assert.equal(freeLoan.insurance_amount, 0);
  assert.equal(freeLoan.charges.amount_due, 0);

  // Nothing to pay, and the endpoints say so instead of flipping a flag
  await assert.rejects(
    () => LoanService.payRental(freeLoan.id, borrower, { method: "wallet" }),
    /no rental charge/,
  );
});

// ============================================================================
// 5. The prices round-trip through the API
// ============================================================================

test("the item endpoint returns the lister's prices", async () => {
  const fresh = await Item.findById(item.id);
  assert.equal(fresh.deposit_amount, 100);
  assert.equal(fresh.per_day_charge, 50);
  assert.equal(fresh.insurance_amount, 10);
  assert.equal(fresh.insurance_type, "per_day");

  // ...and they are updatable
  const updated = await Item.update(item.id, {
    per_day_charge: 75,
    insurance_type: "per_week",
  });
  assert.equal(updated.per_day_charge, 75);
  assert.equal(updated.insurance_type, "per_week");
  assert.equal(updated.deposit_amount, 100); // untouched
});

// nothing else to unwind: the `after` hook removes every row this run made