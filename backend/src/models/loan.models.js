const { pool } = require("../config/db.config");

// `stage`  is derived , so the app doesnt have to interpret hand_over_at / request_at
const LOAN_SELECT = `
    l.id , l.request_id , l.item_id , l.borrower_id , l.owner_id, 
    to_char(l.start_date , 'YYYY-MM-DD') AS start_date,
    to_char(l.end_date, 'YYYY-MM-DD') AS end_date,
    l.status , l.handed_over_at , l.returned_at , l.created_at , l.updated_at,
    l.deposit_amount::float8 AS deposit_amount,
    l.insurance_amount::float8 AS insurance_amount,
    l.per_day_charge::float8 AS per_day_charge,
    l.rental_days,
    l.rental_total::float8 AS rental_total,
    l.rental_paid , l.rental_paid_at , l.rental_method , l.rental_reference,
    l.deposit_paid , l.insurance_paid , l.deposit_refunded,
    l.deposit_paid_at , l.insurance_paid_at , l.deposit_refunded_at,
    l.deposit_method , l.insurance_method ,
    l.deposit_reference , l.insurance_reference , l.refund_reference,
    COALESCE(i.item_value, 0)::float8 AS item_value,
    CASE
        WHEN l.returned_at IS NOT NULL THEN 'returned'
        WHEN l.handed_over_at IS NULL THEN 'awaiting_handover'
        WHEN l.status = 'overdue' THEN 'overdue'
        ELSE 'on_loan'
    END AS stage,
    i.title AS item_title , i.image_url AS item_image,
    b.full_name AS borrower_name, b.avatar AS borrower_avatar,
    o.full_name AS owner_name, o.avatar AS owner_avatar
`;

const LOAN_FROM = `
  FROM loans l
  JOIN items i ON i.id = l.item_id
  JOIN users b ON b.id = l.borrower_id
  JOIN users o ON o.id = l.owner_id
`;

// Runs several queries as one unit: all succeed or none do
const withTransaction = async (fn) => {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const result = await fn(client);
    await client.query("COMMIT");
    return result;
  } catch (err) {
    await client.query("ROLLBACK");
    throw err;
  } finally {
    client.release(); // always give the connection back to the pool
  }
};

// Loans past end_date that were handed over but not returned become 'overdue'.
// Called before every read , so no scheduled job is needed yet
const markOverdue = async () => {
  await pool.query(
    `UPDATE loans SET status= 'overdue'
        WHERE status = 'active' AND handed_over_at IS NOT NULL AND end_date < CURRENT_DATE`,
  );
};

// Small lookup of a borrow request (so this module doesn't depend on the requests model)
const findRequest = async (id) => {
  const { rows } = await pool.query(
    `SELECT br.id , br.status, br.requester_id , i.owner_id
            FROM borrow_requests br
            JOIN items i ON i.id = br.item_id
            WHERE br.id = $1`,
    [id],
  );
  return rows[0];
};

// Same request, plus everything the charges quote needs: the loan dates, what
// the item is worth and the PRICES the lister set (deposit, per-day charge,
// insurance amount + how the insurance is applied).
const findRequestForCharges = async (id) => {
  const { rows } = await pool.query(
    `SELECT br.id , br.status, br.requester_id, br.item_id , i.owner_id ,
            to_char(br.start_date , 'YYYY-MM-DD') AS start_date,
            to_char(br.end_date , 'YYYY-MM-DD') AS end_date,
            COALESCE(i.item_value, 0)::float8 AS item_value,
            COALESCE(i.deposit_amount, 0)::float8 AS deposit_amount,
            COALESCE(i.per_day_charge, 0)::float8 AS per_day_charge,
            COALESCE(i.insurance_amount, 0)::float8 AS insurance_amount,
            i.insurance_type
            FROM borrow_requests br
            JOIN items i ON i.id = br.item_id
            WHERE br.id = $1`,
    [id],
  );
  return rows[0];
};

const findByRequestId = async (requestId) => {
  const { rows } = await pool.query(
    "SELECT id FROM loans WHERE request_id = $1",
    [requestId],
  );
  return rows[0];
};

// handover code is only selected here (single loan); the service decides who may see it
const findById = async (id) => {
  const { rows } = await pool.query(
    `SELECT ${LOAN_SELECT}, l.handover_code ${LOAN_FROM} WHERE l.id = $1`,
    [id]
  );
  return rows[0];
};
// Copies item, poeple and dates Straight from the apporved request in ONE statement.
// The Where re-checks status = 'approved', so it cant be bypassed by a race.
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
  const { rows } = await pool.query(
    `INSERT INTO loans (request_id, item_id, borrower_id, owner_id, start_date, end_date, handover_code,
                        deposit_amount, insurance_amount,
                        per_day_charge, rental_days, rental_total)
        SELECT br.id , br.item_id, br.requester_id, i.owner_id, br.start_date, br.end_date , $2, $3, $4,
               $5, $6, $7
        FROM borrow_requests br
        JOIN items i on i.id = br.item_id
        WHERE br.id = $1 AND br.status = 'approved'
        RETURNING id`,
    [requestId, code, depositAmount, insuranceAmount, perDayCharge, rentalDays, rentalTotal],
  );
  return rows[0] ? findById(rows[0].id) : undefined;
};

// Deposit / insurance amounts can be re-sent with the loan, so the owner can
// adjust them (or the request dates changed) before the borrower pays.
const setCharges = async (loanId, charges = {}) => {
  const { depositAmount, insuranceAmount } = charges;
  const { rows } = await pool.query(
    `UPDATE loans
        SET deposit_amount   = COALESCE($2, deposit_amount),
            insurance_amount = COALESCE($3, insurance_amount),
            updated_at = NOW()
      WHERE id = $1
      RETURNING id`,
    [loanId, depositAmount ?? null, insuranceAmount ?? null],
  );
  return rows[0] ? findById(rows[0].id) : undefined;
};

// Is this item currently out with someone (handed over , not returned)?
const itemIsOnLoan = async (itemId) => {
  const { rows } = await pool.query(
    `SELECT 1 FROM loans
        WHERE item_id = $1 AND handed_over_at IS NOT NULL AND returned_at IS NULL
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
    where += `AND l.status = $${params.length}`;
  }
  const count = await pool.query(
    `SELECT COUNT(*)::int AS total ${LOAN_FROM} WHERE ${where}`,
    params,
  );
  const { rows } = await pool.query(
    `SELECT ${LOAN_SELECT} ${LOAN_FROM}
        WHERE ${where}
        ORDER BY l.created_at DESC
        LIMIT $${params.length + 1} OFFSET $${params.length + 2}`,
    [...params, limit, offset],
  );
  return { loans: rows, total: count.rows[0].total };
};

const findByBorrower = (userId, opts) =>
  findList("l.borrower_id = $1", [userId], opts);
const findByOwner = (userId, opts) =>
  findList("l.owner_id = $1", [userId], opts);

// Admin list: every loan, newest first, with optional status / stage / search.
// `stage` mirrors the derived CASE in LOAN_SELECT so filtering matches what
// the apps see (the column itself is never stored).
const STAGE_WHERE = {
  awaiting_handover:
    "l.handed_over_at IS NULL AND l.returned_at IS NULL",
  on_loan:
    "l.handed_over_at IS NOT NULL AND l.returned_at IS NULL AND l.status <> 'overdue'",
  overdue: "l.status = 'overdue' AND l.returned_at IS NULL",
  returned: "l.returned_at IS NOT NULL",
};

const findAll = async ({ status, stage, search, limit = 10, offset = 0 } = {}) => {
  const params = [];
  let where = "TRUE";

  if (status) {
    params.push(status);
    where += ` AND l.status = $${params.length}`;
  }
  if (stage) {
    where += ` AND (${STAGE_WHERE[stage]})`;
  }
  if (search) {
    params.push(`%${search}%`);
    where += ` AND (i.title ILIKE $${params.length}
              OR b.full_name ILIKE $${params.length}
              OR o.full_name ILIKE $${params.length})`;
  }

  const count = await pool.query(
    `SELECT COUNT(*)::int AS total ${LOAN_FROM} WHERE ${where}`,
    params,
  );
  const { rows } = await pool.query(
    `SELECT ${LOAN_SELECT} ${LOAN_FROM}
       WHERE ${where}
       ORDER BY l.created_at DESC, l.id DESC
       LIMIT $${params.length + 1} OFFSET $${params.length + 2}`,
    [...params, limit, offset],
  );
  return { loans: rows, total: count.rows[0].total };
};

// Handover: loans gets a timestamp AND the item becomes unavailable together.
// The Where makes it atomic: it only matches if the handover hasn't happened yet.
const markHandedOver = (loanId) =>
  withTransaction(async (client) => {
    const { rows } = await client.query(
      `UPDATE loans SET handed_over_at = NOW()
       WHERE id = $1 AND status = 'active' AND handed_over_at IS NULL
       RETURNING item_id`,
      [loanId]
    );
    if (!rows[0]) return false;

    await client.query("UPDATE items SET is_available = FALSE WHERE id = $1", [rows[0].item_id]);
    return true;
  });

// Return : Loan is closed AND the item becomes available again, together.
// A paid deposit is released in the SAME transaction, so the money and the
// item can never disagree about whether the loan is finished.
const markReturned = (loanId, refundReference = null) =>
  withTransaction(async (client) => {
    const { rows } = await client.query(
      `UPDATE loans SET status = 'returned', returned_at = NOW()
       WHERE id = $1 AND handed_over_at IS NOT NULL AND returned_at IS NULL
       RETURNING item_id, deposit_amount, deposit_paid, deposit_refunded`,
      [loanId]
    );
    if (!rows[0]) return { returned: false, refunded: false, refundedAmount: 0 };

    const loan = rows[0];
    const refunded =
      loan.deposit_paid === true && loan.deposit_refunded !== true;

    if (refunded) {
      await client.query(
        `UPDATE loans
            SET deposit_refunded = TRUE,
                deposit_refunded_at = NOW(),
                refund_reference = $2,
                updated_at = NOW()
          WHERE id = $1`,
        [loanId, refundReference],
      );
    }

    await client.query("UPDATE items SET is_available = TRUE WHERE id = $1", [loan.item_id]);
    return {
      returned: true,
      refunded,
      refundedAmount: refunded ? Number(loan.deposit_amount) : 0,
    };
  });

// ---- payments (mock gateway: the app records the intent, the state flips) ----

// The rental charge is the per-day part of the loan: it can be paid once the
// deposit is secured, and it does not depend on the insurance.
const markRentalPaid = (loanId, method, reference) =>
  withTransaction(async (client) => {
    const { rows } = await client.query(
      `UPDATE loans
          SET rental_paid = TRUE,
              rental_paid_at = NOW(),
              rental_method = $2,
              rental_reference = $3,
              updated_at = NOW()
        WHERE id = $1 AND rental_paid = FALSE AND rental_total > 0
        RETURNING id`,
      [loanId, method ?? null, reference ?? null],
    );
    if (!rows[0]) return false;
    return true;
  });

const markDepositPaid = (loanId, method, reference) =>
  withTransaction(async (client) => {
    const { rows } = await client.query(
      `UPDATE loans
          SET deposit_paid = TRUE,
              deposit_paid_at = NOW(),
              deposit_method = $2,
              deposit_reference = $3,
              updated_at = NOW()
        WHERE id = $1 AND deposit_paid = FALSE
        RETURNING id`,
      [loanId, method ?? null, reference ?? null],
    );
    if (!rows[0]) return false;
    return true;
  });

const markInsurancePaid = (loanId, method, reference) =>
  withTransaction(async (client) => {
    const { rows } = await client.query(
      `UPDATE loans
          SET insurance_paid = TRUE,
              insurance_paid_at = NOW(),
              insurance_method = $2,
              insurance_reference = $3,
              updated_at = NOW()
        WHERE id = $1 AND insurance_paid = FALSE
        RETURNING id`,
      [loanId, method ?? null, reference ?? null],
    );
    if (!rows[0]) return false;
    return true;
  });

const markDepositRefunded = (loanId, reference) =>
  withTransaction(async (client) => {
    const { rows } = await client.query(
      `UPDATE loans
          SET deposit_refunded = TRUE,
              deposit_refunded_at = NOW(),
              refund_reference = $2,
              updated_at = NOW()
        WHERE id = $1 AND deposit_paid = TRUE AND deposit_refunded = FALSE
        RETURNING id, deposit_amount`,
      [loanId, reference ?? null],
    );
    return rows[0] ? { refundedAmount: Number(rows[0].deposit_amount) } : null;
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
    markDepositRefunded
}
