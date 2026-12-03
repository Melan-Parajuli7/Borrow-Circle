const { db, pool } = require("../config/db.config");

// `stage` is derived, so the app doesnt have to interpret hand_over_at / request_at
const LOAN_SELECT = `
    l.id, l.request_id, l.item_id, l.borrower_id, l.owner_id,
    l.start_date, l.end_date,
    l.status, l.handed_over_at, l.returned_at, l.created_at, l.updated_at,
    l.deposit_amount, l.insurance_amount,
    l.per_day_charge,
    l.rental_days,
    l.rental_total,
    l.rental_paid, l.rental_paid_at, l.rental_method, l.rental_reference,
    l.deposit_paid, l.insurance_paid, l.deposit_refunded,
    l.deposit_paid_at, l.insurance_paid_at, l.deposit_refunded_at,
    l.deposit_method, l.insurance_method,
    l.deposit_reference, l.insurance_reference, l.refund_reference,
    i.item_value,
    CASE
        WHEN l.returned_at IS NOT NULL THEN 'returned'
        WHEN l.handed_over_at IS NULL THEN 'awaiting_handover'
        WHEN l.status = 'overdue' THEN 'overdue'
        ELSE 'on_loan'
    END AS stage,
    i.title AS item_title, i.image_url AS item_image,
    b.full_name AS borrower_name, b.avatar AS borrower_avatar,
    o.full_name AS owner_name, o.avatar AS owner_avatar
`;

const LOAN_FROM = `
  FROM loans l
  JOIN items i ON i.id = l.item_id
  JOIN users b ON b.id = l.borrower_id
  JOIN users o ON o.id = l.owner_id
`;

// Runs several queries as one unit: all succeed or none do.
// db.transaction(fn) returns a wrapper; call it to actually run fn.
const withTransaction = (fn) => db.transaction(fn)();

// Loans past end_date that were handed over but not returned become 'overdue'.
// Called before every read, so no scheduled job is needed yet
const markOverdue = async () => {
  await pool.query(
    `UPDATE loans SET status = 'overdue'
        WHERE status = 'active' AND handed_over_at IS NOT NULL AND end_date < date('now')`,
  );
};

// Small lookup of a borrow request (so this module doesn't depend on the requests model)
const findRequest = async (id) => {
  const { rows } = await pool.query(
    `SELECT br.id, br.status, br.requester_id, i.owner_id
            FROM borrow_requests br
            JOIN items i ON i.id = br.item_id
            WHERE br.id = ?`,
    [id],
  );
  return rows[0];
};

// Same request, plus everything the charges quote needs: the loan dates, what
// the item is worth and the PRICES the lister set (deposit, per-day charge,
// insurance amount + how the insurance is applied).
const findRequestForCharges = async (id) => {
  const { rows } = await pool.query(
    `SELECT br.id, br.status, br.requester_id, br.item_id, i.owner_id,
            br.start_date, br.end_date,
            i.item_value, i.deposit_amount, i.per_day_charge,
            i.insurance_amount, i.insurance_type
            FROM borrow_requests br
            JOIN items i ON i.id = br.item_id
            WHERE br.id = ?`,
    [id],
  );
  return rows[0];
};

const findByRequestId = async (requestId) => {
  const { rows } = await pool.query(
    "SELECT id FROM loans WHERE request_id = ?",
    [requestId],
  );
  return rows[0];
};

const formatLoan = (row) =>
  row
    ? {
        ...row,
        rental_paid: Boolean(row.rental_paid),
        deposit_paid: Boolean(row.deposit_paid),
        insurance_paid: Boolean(row.insurance_paid),
        deposit_refunded: Boolean(row.deposit_refunded),
      }
    : row;

// handover code is only selected here (single loan); the service decides who may see it
const findById = async (id) => {
  const { rows } = await pool.query(
    `SELECT ${LOAN_SELECT}, l.handover_code ${LOAN_FROM} WHERE l.id = ?`,
    [id],
  );
  return formatLoan(rows[0]);
};

// Copies item, people and dates straight from the approved request in ONE statement.
// The WHERE re-checks status = 'approved', so it cant be bypassed by a race.
// The charges are passed in (never recomputed here) because the borrower has
// already seen them at approval time: the loan freezes those numbers.
const createFromRequest = async (requestId, code, charges = {}) => {
  const {
    depositAmount = 0,
    insuranceAmount = 0,
    perDayCharge = 0,
    rentalDays = 0,
    rentalTotal = 0,
  } = charges;
  const info = db
    .prepare(
      `INSERT INTO loans (request_id, item_id, borrower_id, owner_id, start_date, end_date, handover_code,
                          deposit_amount, insurance_amount,
                          per_day_charge, rental_days, rental_total)
       SELECT br.id, br.item_id, br.requester_id, i.owner_id, br.start_date, br.end_date, ?, ?, ?,
              ?, ?, ?
       FROM borrow_requests br
       JOIN items i ON i.id = br.item_id
       WHERE br.id = ? AND br.status = 'approved'`,
    )
    .run(code, depositAmount, insuranceAmount, perDayCharge, rentalDays, rentalTotal, requestId);
  return info.changes > 0 ? findById(info.lastInsertRowid) : undefined;
};

// Deposit / insurance amounts can be re-sent with the loan, so the owner can
// adjust them (or the request dates changed) before the borrower pays.
const setCharges = async (loanId, charges = {}) => {
  const { depositAmount, insuranceAmount } = charges;
  const { rowCount } = await pool.query(
    `UPDATE loans
        SET deposit_amount   = COALESCE(?, deposit_amount),
            insurance_amount = COALESCE(?, insurance_amount),
            updated_at = datetime('now')
      WHERE id = ?`,
    [depositAmount ?? null, insuranceAmount ?? null, loanId],
  );
  return rowCount > 0 ? findById(loanId) : undefined;
};

// Is this item currently out with someone (handed over, not returned)?
const itemIsOnLoan = async (itemId) => {
  const { rows } = await pool.query(
    `SELECT 1 FROM loans
        WHERE item_id = ? AND handed_over_at IS NOT NULL AND returned_at IS NULL
        LIMIT 1`,
    [itemId],
  );
  return rows.length > 0;
};

// Shared list query: whereSql decides the perspective (borrower or owner)
const findList = async (
  whereSql,
  values,
  { status, limit = 10, offset = 0 } = {},
) => {
  const params = [...values];
  let where = whereSql;

  if (status) {
    params.push(status);
    where += ` AND l.status = ?`;
  }
  const count = await pool.query(
    `SELECT COUNT(*) AS total ${LOAN_FROM} WHERE ${where}`,
    params,
  );
  const { rows } = await pool.query(
    `SELECT ${LOAN_SELECT} ${LOAN_FROM}
        WHERE ${where}
        ORDER BY l.created_at DESC
        LIMIT ? OFFSET ?`,
    [...params, limit, offset],
  );
  return { loans: rows.map(formatLoan), total: count.rows[0].total };
};

const findByBorrower = (userId, opts) =>
  findList("l.borrower_id = ?", [userId], opts);
const findByOwner = (userId, opts) =>
  findList("l.owner_id = ?", [userId], opts);

// Admin list: every loan, newest first, with optional status / stage / search.
// `stage` mirrors the derived CASE in LOAN_SELECT so filtering matches what
// the apps see (the column itself is never stored).
const STAGE_WHERE = {
  awaiting_handover: "l.handed_over_at IS NULL AND l.returned_at IS NULL",
  on_loan: "l.handed_over_at IS NOT NULL AND l.returned_at IS NULL AND l.status <> 'overdue'",
  overdue: "l.status = 'overdue' AND l.returned_at IS NULL",
  returned: "l.returned_at IS NOT NULL",
};

const findAll = async ({ status, stage, search, limit = 10, offset = 0 } = {}) => {
  const params = [];
  let where = "TRUE";

  if (status) {
    params.push(status);
    where += ` AND l.status = ?`;
  }
  if (stage) {
    where += ` AND (${STAGE_WHERE[stage]})`;
  }
  if (search) {
    params.push(`%${search}%`);
    where += ` AND (i.title LIKE ? OR b.full_name LIKE ? OR o.full_name LIKE ?)`;
    params.push(`%${search}%`, `%${search}%`);
  }

  const count = await pool.query(
    `SELECT COUNT(*) AS total ${LOAN_FROM} WHERE ${where}`,
    params,
  );
  const { rows } = await pool.query(
    `SELECT ${LOAN_SELECT} ${LOAN_FROM}
       WHERE ${where}
       ORDER BY l.created_at DESC, l.id DESC
       LIMIT ? OFFSET ?`,
    [...params, limit, offset],
  );
  return { loans: rows.map(formatLoan), total: count.rows[0].total };
};

// Handover: loans gets a timestamp AND the item becomes unavailable together.
// The WHERE makes it atomic: it only matches if the handover hasn't happened yet.
const markHandedOver = (loanId) =>
  withTransaction(() => {
    const info = db
      .prepare(
        `UPDATE loans SET handed_over_at = datetime('now')
        WHERE id = ? AND status = 'active' AND handed_over_at IS NULL`,
      )
      .run(loanId);
    if (info.changes === 0) return false;
    const row = db.prepare("SELECT item_id FROM loans WHERE id = ?").get(loanId);
    db.prepare("UPDATE items SET is_available = 0 WHERE id = ?").run(row.item_id);
    return true;
  });

// Return: Loan is closed AND the item becomes available again, together.
// A paid deposit is released in the SAME transaction, so the money and the
// item can never disagree about whether the loan is finished.
const markReturned = (loanId, refundReference = null) =>
  withTransaction(() => {
    const loan = db
      .prepare(
        `UPDATE loans SET status = 'returned', returned_at = datetime('now')
        WHERE id = ? AND handed_over_at IS NOT NULL AND returned_at IS NULL`,
      )
      .run(loanId);
    if (loan.changes === 0) return { returned: false, refunded: false, refundedAmount: 0 };

    const row = db
      .prepare(
        "SELECT item_id, borrower_id, deposit_amount, deposit_paid, deposit_refunded, deposit_method FROM loans WHERE id = ?",
      )
      .get(loanId);
    const refunded = row.deposit_paid === 1 && row.deposit_refunded !== 1;

    if (refunded) {
      db.prepare(
        `UPDATE loans
            SET deposit_refunded = 1,
                deposit_refunded_at = datetime('now'),
                refund_reference = ?,
                updated_at = datetime('now')
          WHERE id = ?`,
      ).run(refundReference, loanId);

      if (row.deposit_method === "wallet" && Number(row.deposit_amount) > 0) {
        db.prepare(
          `UPDATE users
              SET wallet_balance = ROUND(wallet_balance + ?, 2),
                  updated_at = datetime('now')
            WHERE id = ?`,
        ).run(Number(row.deposit_amount), row.borrower_id);
      }
    }

    db.prepare("UPDATE items SET is_available = 1 WHERE id = ?").run(row.item_id);
    return {
      returned: true,
      refunded,
      refundedAmount: refunded ? Number(row.deposit_amount) : 0,
    };
  });

// ---- payments (wallet deduction + gateway reference recording) ----

const debitWalletIfNeeded = (borrowerId, method, amount) => {
  const numAmount = Number(amount) || 0;
  if (method !== "wallet" || numAmount <= 0) return true;
  const debited = db
    .prepare(
      `UPDATE users
          SET wallet_balance = ROUND(wallet_balance - ?, 2),
              updated_at = datetime('now')
        WHERE id = ? AND wallet_balance >= ?`,
    )
    .run(numAmount, borrowerId, numAmount);
  return debited.changes > 0;
};

// The rental charge is the per-day part of the loan: it can be paid once the
// deposit is secured, and it does not depend on the insurance.
const markRentalPaid = (loanId, method, reference) =>
  withTransaction(() => {
    const row = db
      .prepare(
        "SELECT borrower_id, rental_total, rental_paid FROM loans WHERE id = ?",
      )
      .get(loanId);
    if (!row || row.rental_paid === 1 || Number(row.rental_total) <= 0) {
      return { ok: false, reason: "already_paid" };
    }
    if (!debitWalletIfNeeded(row.borrower_id, method, row.rental_total)) {
      return { ok: false, reason: "insufficient_balance" };
    }
    const info = db
      .prepare(
        `UPDATE loans
            SET rental_paid = 1,
                rental_paid_at = datetime('now'),
                rental_method = ?,
                rental_reference = ?,
                updated_at = datetime('now')
          WHERE id = ? AND rental_paid = 0 AND rental_total > 0`,
      )
      .run(method ?? null, reference ?? null, loanId);
    return { ok: info.changes > 0, reason: info.changes > 0 ? null : "already_paid" };
  });

const markDepositPaid = (loanId, method, reference) =>
  withTransaction(() => {
    const row = db
      .prepare(
        "SELECT borrower_id, deposit_amount, deposit_paid FROM loans WHERE id = ?",
      )
      .get(loanId);
    if (!row || row.deposit_paid === 1) {
      return { ok: false, reason: "already_paid" };
    }
    if (!debitWalletIfNeeded(row.borrower_id, method, row.deposit_amount)) {
      return { ok: false, reason: "insufficient_balance" };
    }
    const info = db
      .prepare(
        `UPDATE loans
            SET deposit_paid = 1,
                deposit_paid_at = datetime('now'),
                deposit_method = ?,
                deposit_reference = ?,
                updated_at = datetime('now')
          WHERE id = ? AND deposit_paid = 0`,
      )
      .run(method ?? null, reference ?? null, loanId);
    return { ok: info.changes > 0, reason: info.changes > 0 ? null : "already_paid" };
  });

const markInsurancePaid = (loanId, method, reference) =>
  withTransaction(() => {
    const row = db
      .prepare(
        "SELECT borrower_id, insurance_amount, insurance_paid FROM loans WHERE id = ?",
      )
      .get(loanId);
    if (!row || row.insurance_paid === 1) {
      return { ok: false, reason: "already_paid" };
    }
    if (!debitWalletIfNeeded(row.borrower_id, method, row.insurance_amount)) {
      return { ok: false, reason: "insufficient_balance" };
    }
    const info = db
      .prepare(
        `UPDATE loans
            SET insurance_paid = 1,
                insurance_paid_at = datetime('now'),
                insurance_method = ?,
                insurance_reference = ?,
                updated_at = datetime('now')
          WHERE id = ? AND insurance_paid = 0`,
      )
      .run(method ?? null, reference ?? null, loanId);
    return { ok: info.changes > 0, reason: info.changes > 0 ? null : "already_paid" };
  });

const markDepositRefunded = (loanId, reference) =>
  withTransaction(() => {
    const row = db
      .prepare(
        "SELECT borrower_id, deposit_amount, deposit_method FROM loans WHERE id = ? AND deposit_paid = 1 AND deposit_refunded = 0",
      )
      .get(loanId);
    if (!row) return null;
    const info = db
      .prepare(
        `UPDATE loans
            SET deposit_refunded = 1,
                deposit_refunded_at = datetime('now'),
                refund_reference = ?,
                updated_at = datetime('now')
          WHERE id = ? AND deposit_paid = 1 AND deposit_refunded = 0`,
      )
      .run(reference ?? null, loanId);
    if (info.changes === 0) return null;
    if (row.deposit_method === "wallet" && Number(row.deposit_amount) > 0) {
      db.prepare(
        `UPDATE users
            SET wallet_balance = ROUND(wallet_balance + ?, 2),
                updated_at = datetime('now')
          WHERE id = ?`,
      ).run(Number(row.deposit_amount), row.borrower_id);
    }
    return { refundedAmount: Number(row.deposit_amount) };
  });

module.exports = {
  markOverdue,
  findRequest,
  findRequestForCharges,
  findByRequestId,
  findById,
  createFromRequest,
  setCharges,
  itemIsOnLoan,
  findByBorrower,
  findByOwner,
  findAll,
  markHandedOver,
  markReturned,
  markDepositPaid,
  markInsurancePaid,
  markRentalPaid,
  markDepositRefunded,
}