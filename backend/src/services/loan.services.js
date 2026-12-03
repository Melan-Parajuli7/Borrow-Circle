const crypto = require("crypto");
const Loan = require("../models/loan.models");
const EsewaService = require("./esewa.service");
const AppError = require("../utils/appError");

const STATUESE = ["active", "returned", "overdue"];

// ---- deposit & insurance policy ----
// The lister sets the PRICES of an item: a deposit, a per-day rental charge and
// an insurance amount (applied per loan, per day or per week). Those are the
// numbers the borrower sees and pays.
//
// Legacy fallback: while a lister has not set a price (all three are 0), the
// old policy still applies, so listings made before lister pricing existed keep
// working untouched:
//   Deposit  : a refundable hold of 20% of what the item is worth.
//   Insurance: a non-refundable premium of 5% of the item value per week,
//              rounded UP to whole weeks (1 day still buys 1 week of cover).
const DEPOSIT_RATE = 0.2;
const INSURANCE_RATE = 0.05;
const DAYS_PER_WEEK = 7;
const PAYMENT_METHODS = ["wallet", "card", "bank", "esewa"];

// Money is stored as DECIMAL(10,2): always keep two decimals, never floats.
const round2 = (n) => Math.round((Number(n) + Number.EPSILON) * 100) / 100;

// Calendar days between two 'YYYY-MM-DD' strings (inclusive of both ends)
const durationDays = (start, end) => {
  const a = String(start || "").split("-").map(Number);
  const b = String(end || "").split("-").map(Number);
  if (a.length !== 3 || b.length !== 3 || a.some(Number.isNaN) || b.some(Number.isNaN))
    return 0;
  const diff =
    (Date.UTC(b[0], b[1] - 1, b[2]) - Date.UTC(a[0], a[1] - 1, a[2])) / 86400000;
  return diff + 1;
};

/**
 * The legacy deposit / insurance of the old percentage policy.
 * @param {number} itemValue   what the item is worth
 * @param {number} days        how many days the borrower wants it for
 * @returns the breakdown the apps show the borrower before paying
 */
const calculateDepositAndInsurance = (itemValue, days) => {
  const value = Math.max(0, round2(Number(itemValue) || 0));
  const duration = Math.max(1, Math.round(Number(days) || 1));

  const weeks = Math.max(1, Math.ceil(duration / DAYS_PER_WEEK));
  const depositAmount = round2(value * DEPOSIT_RATE);
  const insuranceAmount = round2(value * INSURANCE_RATE * weeks);

  return {
    item_value: value,
    duration_days: duration,
    weeks,
    deposit_rate: DEPOSIT_RATE,
    insurance_rate: INSURANCE_RATE,
    insurance_rate_per_week: INSURANCE_RATE,
    deposit_amount: depositAmount,
    insurance_amount: insuranceAmount,
    total_amount: round2(depositAmount + insuranceAmount),
  };
};

/**
 * Works out everything the borrower pays for one loan, from the PRICES the
 * lister set on the item and the dates of the request.
 *
 * Every number is worked out here, once, and then frozen on the loan: the
 * deposit and the insurance are copied as amounts, the rental is copied as
 * per-day charge x days, so a later price change never rewrites a live loan.
 *
 * @param {object} item    the item row (item_value + the lister's prices)
 * @param {string} startDate 'YYYY-MM-DD'
 * @param {string} endDate   'YYYY-MM-DD'
 * @returns the charges breakdown the apps show before any payment
 */
const calculateLoanCharges = (item = {}, startDate, endDate) => {
  const itemValue = Math.max(0, round2(Number(item.item_value) || 0));
  const days = Math.max(1, durationDays(startDate, endDate) || 1);

  // What the lister set. 0 means "not set", which falls back to the legacy rate.
  const setDeposit = Math.max(0, round2(Number(item.deposit_amount) || 0));
  const setPerDay = Math.max(0, round2(Number(item.per_day_charge) || 0));
  const setInsurance = Math.max(0, round2(Number(item.insurance_amount) || 0));
  const insuranceType = String(item.insurance_type || "per_loan");

  // Deposit: the lister's fixed amount, else 20% of the item value.
  const depositAmount = setDeposit > 0 ? setDeposit : round2(itemValue * DEPOSIT_RATE);

  // Rental: the per-day charge times the whole loan length (both ends included).
  const rentalTotal = round2(setPerDay * days);

  // Insurance: the lister's amount, applied the way they chose.
  let insuranceAmount;
  let insuranceBasis;
  if (setInsurance > 0) {
    if (insuranceType === "per_day") {
      insuranceAmount = round2(setInsurance * days);
      insuranceBasis = "per_day";
    } else if (insuranceType === "per_week") {
      const weeks = Math.max(1, Math.ceil(days / DAYS_PER_WEEK));
      insuranceAmount = round2(setInsurance * weeks);
      insuranceBasis = "per_week";
    } else {
      insuranceAmount = setInsurance;
      insuranceBasis = "per_loan";
    }
  } else {
    // Legacy fallback: 5% of the value per week, rounded up to whole weeks.
    const weeks = Math.max(1, Math.ceil(days / DAYS_PER_WEEK));
    insuranceAmount = round2(itemValue * INSURANCE_RATE * weeks);
    insuranceBasis = "per_week";
  }

  const weeks = Math.max(1, Math.ceil(days / DAYS_PER_WEEK));

  return {
    item_value: itemValue,
    duration_days: days,
    weeks,
    // What the lister set, so the apps can show "you chose this"
    deposit_amount_set: setDeposit,
    per_day_charge_set: setPerDay,
    insurance_amount_set: setInsurance,
    insurance_type: insuranceType,
    insurance_basis: insuranceBasis,
    // What the borrower actually pays
    deposit_amount: depositAmount,
    per_day_charge: setPerDay,
    rental_days: days,
    rental_total: rentalTotal,
    insurance_amount: insuranceAmount,
    total_amount: round2(depositAmount + rentalTotal + insuranceAmount),
  };
};

// Present the money/payment state of a loan for the apps.
const presentCharges = (loan) => ({
  item_value: loan.item_value ?? 0,
  deposit_amount: loan.deposit_amount ?? 0,
  insurance_amount: loan.insurance_amount ?? 0,
  per_day_charge: loan.per_day_charge ?? 0,
  rental_days: loan.rental_days ?? 0,
  rental_total: loan.rental_total ?? 0,
  deposit_paid: Boolean(loan.deposit_paid),
  insurance_paid: Boolean(loan.insurance_paid),
  rental_paid: Boolean(loan.rental_paid),
  deposit_refunded: Boolean(loan.deposit_refunded),
  deposit_paid_at: loan.deposit_paid_at ?? null,
  insurance_paid_at: loan.insurance_paid_at ?? null,
  rental_paid_at: loan.rental_paid_at ?? null,
  deposit_refunded_at: loan.deposit_refunded_at ?? null,
  deposit_method: loan.deposit_method ?? null,
  insurance_method: loan.insurance_method ?? null,
  rental_method: loan.rental_method ?? null,
  deposit_reference: loan.deposit_reference ?? null,
  insurance_reference: loan.insurance_reference ?? null,
  rental_reference: loan.rental_reference ?? null,
  refund_reference: loan.refund_reference ?? null,
  // How much the borrower still owes before the handover
  amount_due: round2(
    (Boolean(loan.deposit_paid) ? 0 : (loan.deposit_amount ?? 0)) +
      (Boolean(loan.insurance_paid) ? 0 : (loan.insurance_amount ?? 0)) +
      (Boolean(loan.rental_paid) ? 0 : (loan.rental_total ?? 0)),
  ),
});

// ---- helpers ----
const parseId = (value, label = "id") => {
  const n = Number(value);
  if (!Number.isInteger(n) || n <= 0)
    throw new AppError(`Invalid ${label}`, 400);
  return n;
};

// Generate the 6 digits code -> for this i am using crypto.randomInt is secure than Math.random is not
const generateCode = () =>
  String(crypto.randomInt(0, 1000000)).padStart(6, "0");

// the handover code is a sceret between app and borrower:
// the borrower sees it until handover, nobody else ever does ( not even the owner ).
const present = (loan, user) => {
  const { handover_code, ...rest } = loan;
  if (user.id === loan.borrower_id && loan.stage === "awaiting_handover") {
    rest.handover_code = handover_code;
  }
  return rest;
};

const pageParams = (query) => {
  const page = Math.max(parseInt(query.page) || 1, 1);
  const limit = Math.min(Math.max(parseInt(query.limit) || 10, 1), 50);
  const status = query.status ? String(query.status).toLowerCase() : undefined;
  if(status && !STATUESE.includes(status))
    throw new AppError(`Status must be one of: ${STATUESE.join(", ")}`, 400);
  return {page , limit, status, offset: (page -1)*limit};
};

const paginated = ({loans , total}, {page , limit}) => ({
    loans , page, limit , total , totalPages: Math.ceil(total / limit),
});

// Loads a loan (404 if missing). Refreshes overdue statuses first.
const load = async (id) => {
  await Loan.markOverdue();                       // <- not markHandOver
  const loan = await Loan.findById(parseId(id, "loan id"));
  if (!loan) throw new AppError("Loan not found", 404);
  return loan;
};

const mustbeOwner = (loan, user, action) => {
    if(loan.owner_id !== user.id)
        throw new AppError(`Only the item owner can ${action}`, 403); 
};

// ----- create -----

const createLoan = async (user , body = {}) => {
    const requestId = parseId(body.request_id, "request id");

    const request = await Loan.findRequestForCharges(requestId);
    if(!request) throw new AppError("Request not found", 404);

    // Rule 1: only the item's onwer starts the loan
    if(request.owner_id !== user.id)
        throw new AppError("Only the item owner can start a loan", 403);

    // Rule 2: the request must be approved first
    if(request.status !== "approved")
        throw new AppError(`Only approved requests can become loans (this one is ${request.status})`, 409);

    // Rule 3: one loan per Request
    if(await Loan.findByRequestId(requestId))
        throw new AppError("A loan already exists for this request", 409);

    // The charges are worked out once, when the loan is born, so nobody can
    // change them after the borrower has seen the numbers. They are frozen on
    // the loan, which is why editing the item prices later is safe.
    const charges = calculateLoanCharges(
        request,
        request.start_date,
        request.end_date,
    );

    try{
        const loan = await Loan.createFromRequest(requestId, generateCode(), {
            depositAmount: charges.deposit_amount,
            insuranceAmount: charges.insurance_amount,
            perDayCharge: charges.per_day_charge,
            rentalDays: charges.rental_days,
            rentalTotal: charges.rental_total,
        });
        if(!loan) throw new AppError("This request can no longer become a loan", 409);
        const presented = present(loan , user); // owner doesnt get the code back
        presented.charges = presentCharges(loan);
        return presented;
    }catch(err){
        // SQLite unique-constraint error (one loan per request)
        if(err.code && String(err.code).includes("SQLITE_CONSTRAINT"))
            throw new AppError("A loan already exists for this request", 409);
        throw err;
    }
};

// What the borrower will have to pay for a request (before any loan exists).
// Used by the "Review charges" step shown straight after the request is approved.
const quoteRequest = async (requestId , user) => {
    const id = parseId(requestId, "request id");
    const request = await Loan.findRequestForCharges(id);
    if(!request) throw new AppError("Request not found", 404);

    const involved = request.requester_id === user.id || request.owner_id === user.id;
    if(!involved && user.role !== "admin")
        throw new AppError("You are not allowed to view this request", 403);

    const charges = calculateLoanCharges(
        request,
        request.start_date,
        request.end_date,
    );

    return {
        request_id: request.id,
        item_id: request.item_id,
        ...charges,
        ...presentCharges({
            item_value: charges.item_value,
            deposit_amount: charges.deposit_amount,
            insurance_amount: charges.insurance_amount,
            per_day_charge: charges.per_day_charge,
            rental_days: charges.rental_days,
            rental_total: charges.rental_total,
            deposit_paid: false,
            insurance_paid: false,
            rental_paid: false,
            deposit_refunded: false,
        }),
    };
};

// Deposit + insurance state of an existing loan (what the payment screen shows)
const getCharges = async (loanId , user) => {
    const loan = await load(loanId);

    const involved = loan.borrower_id === user.id || loan.owner_id === user.id;
    if(!involved && user.role !== "admin")
        throw new AppError("You are not allowed to view this loan", 403);

    return {
        loan_id: loan.id,
        stage: loan.stage,
        ...presentCharges(loan),
    };
};

// ---- payments ----

// The payment gateway is mocked for the MVP: the app sends which method the
// borrower picked (and optionally a reference from a real gateway later) and
// we record it. Nothing here touches money in the real world yet.
const PAYMENT_REF_PREFIX = "BCPAY";

const normalizePayment = (body = {}) => {
    const method = String(body.method || "").trim().toLowerCase();
    if(!PAYMENT_METHODS.includes(method))
        throw new AppError(`Payment method must be one of: ${PAYMENT_METHODS.join(", ")}`, 400);

    const reference = body.payment_reference
        ? String(body.payment_reference).trim().slice(0, 120)
        : `${PAYMENT_REF_PREFIX}-${Date.now().toString(36).toUpperCase()}-${crypto
            .randomInt(0, 0xffff)
            .toString(16)
            .toUpperCase()
            .padStart(4, "0")}`;

    return { method, reference };
};

const payDeposit = async (loanId , user , body = {}) => {
    const loan = await load(loanId);

    // Rule 1: only the borrower pays
    if(loan.borrower_id !== user.id)
        throw new AppError("Only the borrower can pay the deposit", 403);

    if(loan.deposit_paid)
        throw new AppError("The deposit for this loan is already paid", 409);

    const { method, reference } = normalizePayment(body);
    const result = await Loan.markDepositPaid(loan.id, method, reference);
    if(!result.ok) {
        if (result.reason === "insufficient_balance")
            throw new AppError("Insufficient BorrowCircle wallet balance", 409);
        throw new AppError("The deposit was just paid, please refresh", 409);
    }

    const updated = await Loan.findById(loan.id);
    return {
        ...present(updated, user),
        charges: presentCharges(updated),
        payment: { kind: "deposit", amount: loan.deposit_amount, method, reference },
    };
};

const payInsurance = async (loanId , user , body = {}) => {
    const loan = await load(loanId);

    // Rule 1: only the borrower pays
    if(loan.borrower_id !== user.id)
        throw new AppError("Only the borrower can pay the insurance", 403);

    if(loan.insurance_paid)
        throw new AppError("The insurance for this loan is already paid", 409);

    if(!loan.deposit_paid)
        throw new AppError("Pay the deposit first so the insurance sits on top of it", 409);

    const { method, reference } = normalizePayment(body);
    const result = await Loan.markInsurancePaid(loan.id, method, reference);
    if(!result.ok) {
        if (result.reason === "insufficient_balance")
            throw new AppError("Insufficient BorrowCircle wallet balance", 409);
        throw new AppError("The insurance was just paid, please refresh", 409);
    }

    const updated = await Loan.findById(loan.id);
    return {
        ...present(updated, user),
        charges: presentCharges(updated),
        payment: { kind: "insurance", amount: loan.insurance_amount, method, reference },
    };
};

// The rental charge is the per-day part of the loan. Only the borrower pays
// it, and only once the deposit is secured — the insurance and the rental sit
// side by side on top of it, so either order works after that.
const payRental = async (loanId , user , body = {}) => {
    const loan = await load(loanId);

    // Rule 1: only the borrower pays
    if(loan.borrower_id !== user.id)
        throw new AppError("Only the borrower can pay the rental charge", 403);

    if(loan.rental_paid)
        throw new AppError("The rental charge for this loan is already paid", 409);

    if(loan.rental_total <= 0)
        throw new AppError("This loan has no rental charge to pay", 409);

    if(!loan.deposit_paid)
        throw new AppError("Pay the deposit first so the rental sits on top of it", 409);

    const { method, reference } = normalizePayment(body);
    const result = await Loan.markRentalPaid(loan.id, method, reference);
    if(!result.ok) {
        if (result.reason === "insufficient_balance")
            throw new AppError("Insufficient BorrowCircle wallet balance", 409);
        throw new AppError("The rental was just paid, please refresh", 409);
    }

    const updated = await Loan.findById(loan.id);
    return {
        ...present(updated, user),
        charges: presentCharges(updated),
        payment: { kind: "rental", amount: loan.rental_total, method, reference },
    };
};

// ---- eSewa Intent payments ----

const resolveChargeForKind = (loan, kind) => {
    if (kind === "deposit") {
        if (loan.deposit_paid) throw new AppError("The deposit for this loan is already paid", 409);
        if (Number(loan.deposit_amount) <= 0) throw new AppError("This loan has no deposit to pay", 409);
        return Number(loan.deposit_amount);
    }
    if (kind === "insurance") {
        if (loan.insurance_paid) throw new AppError("The insurance for this loan is already paid", 409);
        if (!loan.deposit_paid) throw new AppError("Pay the deposit first so the insurance sits on top of it", 409);
        if (Number(loan.insurance_amount) <= 0) throw new AppError("This loan has no insurance to pay", 409);
        return Number(loan.insurance_amount);
    }
    if (kind === "rental") {
        if (loan.rental_paid) throw new AppError("The rental charge for this loan is already paid", 409);
        if (!loan.deposit_paid) throw new AppError("Pay the deposit first so the rental sits on top of it", 409);
        if (Number(loan.rental_total) <= 0) throw new AppError("This loan has no rental charge to pay", 409);
        return Number(loan.rental_total);
    }
    throw new AppError("Invalid payment kind. Must be deposit, insurance, or rental", 400);
};

const initiateEsewa = async (loanId, user, body = {}, originBaseUrl = "http://localhost:3000") => {
    const loan = await load(loanId);
    if (loan.borrower_id !== user.id)
        throw new AppError("Only the borrower can initiate eSewa payment", 403);

    const kind = String(body.kind || "deposit").trim().toLowerCase();
    const amount = resolveChargeForKind(loan, kind);
    const transactionUuid = `bc-loan-${loan.id}-${kind}-${Date.now()}`;

    const booking = await EsewaService.initiateIntent({
        amount,
        transactionUuid,
        callbackUrl: `${originBaseUrl}/api/loans/esewa/callback`,
        redirectUrl: `${originBaseUrl}/api/loans/${loan.id}/esewa/callback`,
        properties: {
            customer_id: `USER-${user.id}`,
            remarks: `BorrowCircle ${kind} for loan #${loan.id}`,
        },
    });

    return {
        loan_id: loan.id,
        kind,
        amount,
        transaction_uuid: booking.transaction_uuid,
        product_code: booking.product_code,
        booking_id: booking.data.booking_id,
        deeplink: booking.data.deeplink,
        correlation_id: booking.data.correlation_id,
        sandbox_fallback: Boolean(booking.sandbox_fallback),
        message: booking.message,
    };
};

const verifyEsewa = async (loanId, user, body = {}) => {
    const loan = await load(loanId);
    if (loan.borrower_id !== user.id)
        throw new AppError("Only the borrower can verify eSewa payment", 403);

    const kind = String(body.kind || "deposit").trim().toLowerCase();
    resolveChargeForKind(loan, kind);

    const bookingId = String(body.booking_id || "").trim();
    const correlationId = String(body.correlation_id || "").trim();
    if (!bookingId)
        throw new AppError("booking_id is required to verify eSewa payment", 400);

    const statusRes = await EsewaService.checkStatus({
        bookingId,
        correlationId,
        transactionUuid: body.transaction_uuid,
        allowTestConfirm: Boolean(body.allow_test_confirm),
    });

    const txStatus = String(statusRes?.data?.status || "").toUpperCase();
    if (txStatus !== "SUCCESS") {
        throw new AppError(
            `eSewa payment not completed yet (status: ${txStatus || "UNKNOWN"})`,
            409,
        );
    }

    const reference =
        statusRes?.data?.reference_code ||
        statusRes?.data?.transaction_id ||
        bookingId;

    if (kind === "deposit") return payDeposit(loan.id, user, { method: "esewa", payment_reference: reference });
    if (kind === "insurance") return payInsurance(loan.id, user, { method: "esewa", payment_reference: reference });
    return payRental(loan.id, user, { method: "esewa", payment_reference: reference });
};

const cancelEsewa = async (loanId, user, body = {}) => {
    const loan = await load(loanId);
    if (loan.borrower_id !== user.id)
        throw new AppError("Only the borrower can cancel eSewa payment", 403);

    const bookingId = String(body.booking_id || "").trim();
    if (!bookingId) throw new AppError("booking_id is required", 400);
    return EsewaService.cancelIntent({ bookingId });
};

// Deposit goes back when the loan closes. The owner (or an admin) can also do
// it by hand, e.g. to release a hold early for a trusted borrower.
const refundDeposit = async (loanId , user , body = {}) => {
    const loan = await load(loanId);

    if(loan.owner_id !== user.id && user.role !== "admin")
        throw new AppError("Only the item owner can refund the deposit", 403);

    if(!loan.deposit_paid)
        throw new AppError("No deposit was paid for this loan", 409);

    if(loan.deposit_refunded)
        throw new AppError("The deposit for this loan was already refunded", 409);

    // An owner may only release the money once the item is back.
    if(user.role !== "admin" && loan.stage !== "returned")
        throw new AppError("Confirm the return before refunding the deposit", 409);

    const reference = body.payment_reference
        ? String(body.payment_reference).trim().slice(0, 120)
        : `BCREF-${Date.now().toString(36).toUpperCase()}-${crypto
            .randomInt(0, 0xffff)
            .toString(16)
            .toUpperCase()
            .padStart(4, "0")}`;

    const result = await Loan.markDepositRefunded(loan.id, reference);
    if(!result)
        throw new AppError("The deposit was just refunded, please refresh", 409);

    const updated = await Loan.findById(loan.id);
    return {
        ...present(updated, user),
        charges: presentCharges(updated),
        payment: { kind: "refund", amount: result.refundedAmount, reference },
    };
};

// ---- reads ----

const getBorrowing = async (user , query) => {
    await Loan.markHandedOver();
    const p = pageParams(query);
    return paginated(await Loan.findByBorrower(user.id , p), p);
};

const getLending = async (user , query) => {
    await Loan.markHandedOver();
    const p = pageParams(query);
    return paginated(await Loan.findByOwner(user.id , p), p);
};

const getLoan = async (id , user) => {
    const loan = await load(id);
    const involved = loan.borrower_id === user.id || loan.owner_id === user.id;
    if(!involved && user.role !== "admin")
        throw new AppError("You are not allowed to view this loan", 403);
    return present(loan, user);
};

// ----- handover -----

const handoverLoan = async (id , user , body = {}) => {
    const loan = await load(id);

    mustbeOwner(loan , user , "confirm the handover");

    if(loan.stage !== "awaiting_handover")
        throw new AppError(`This loan is already ${loan.stage.replace("_", " ")}`, 409);

    // Require all non-zero loan charges to be settled before handover.
    const unpaid = [];
    if (Number(loan.deposit_amount || 0) > 0 && !loan.deposit_paid) unpaid.push("deposit");
    if (Number(loan.insurance_amount || 0) > 0 && !loan.insurance_paid) unpaid.push("insurance");
    if (Number(loan.rental_total || 0) > 0 && !loan.rental_paid) unpaid.push("rent");
    if (unpaid.length > 0)
        throw new AppError(
            `Borrower must pay ${unpaid.join(", ")} before confirming handover`,
            409,
        );

    // The code the borrower showed a the meetup
    const code = String(body.code || "").trim();
    if(!code || code !== loan.handover_code)
        throw new AppError("Incorrect handover code", 400);

    // Another loan for this item may still be out (e.g returned late)
    if( await Loan.itemIsOnLoan(loan.item_id))
        throw new AppError("This item is still out on anotther loan", 409);

    if(!(await Loan.markHandedOver(loan.id)))
        throw new AppError("This loan was just changed, please refresh", 409);

    const handed = await Loan.findById(loan.id);
    return {
        ...present(handed, user),
        charges: presentCharges(handed),
    };
};

// ---- return ----

const returnLoan = async (id , user) => {
    const loan = await load(id);

    // The owner confirms they got the item back

    mustbeOwner(loan , user, "confirm the return");

    if(loan.stage !== "on_loan" && loan.stage !== "overdue")
        throw new AppError(
        loan.stage == "returned"
        ? "This loan is already returned"
        : "This item has't been handed over yet",
        409
    );

    if(!(await Loan.markReturned(loan.id, `BCREF-RET-${loan.id}-${Date.now().toString(36).toUpperCase()}`)))
        throw new AppError("This loan was just changed, please refresh", 409);

    const updated = await Loan.findById(loan.id);
    return {
        ...present(updated, user),
        charges: presentCharges(updated),
    };
};

module.exports = {
    createLoan,
    quoteRequest,
    getCharges,
    payDeposit,
    payInsurance,
    payRental,
    initiateEsewa,
    verifyEsewa,
    cancelEsewa,
    refundDeposit,
    getBorrowing,
    getLending,
    getLoan,
    handoverLoan,
    returnLoan,
    calculateDepositAndInsurance,
    calculateLoanCharges
}
