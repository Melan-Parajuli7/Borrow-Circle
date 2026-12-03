const { pool } = require("../config/db.config");

const REVIEW_SELECT = `
    r.id, r.loan_id, l.item_id, r.reviewer_id, r.reviewee_id, r.rating, r.comment, r.created_at,
    rv.full_name AS reviewer_name, rv.avatar AS reviewer_avatar,
    re.full_name AS reviewee_name,
    i.title AS item_title
`;

const REVIEW_FROM = `
    FROM reviews r
    JOIN users rv ON rv.id = r.reviewer_id
    JOIN users re ON re.id = r.reviewee_id
    JOIN loans l ON l.id = r.loan_id
    JOIN items i ON i.id = l.item_id
`;

// finding the loan from the tables using this query
const findLoan = async (id) => {
  const { rows } = await pool.query(
    "SELECT id, borrower_id, owner_id, returned_at FROM loans WHERE id = ?",
    [id],
  );
  return rows[0];
};

const findUser = async (id) => {
  const { rows } = await pool.query(
    "SELECT id, full_name, avatar FROM users WHERE id = ?",
    [id],
  );
  return rows[0];
};

// find by id who has given the review
const findById = async (id) => {
  const { rows } = await pool.query(
    `SELECT ${REVIEW_SELECT} ${REVIEW_FROM} WHERE r.id = ?`,
    [id],
  );
  return rows[0];
};

// creating the review using this INSERT
const create = async ({ loan_id, reviewer_id, reviewee_id, rating, comment }) => {
  const { rows } = await pool.insert(
    `INSERT INTO reviews (loan_id, reviewer_id, reviewee_id, rating, comment)
     VALUES (?, ?, ?, ?, ?)`,
    [loan_id, reviewer_id, reviewee_id, rating, comment],
  );
  return findById(rows[0].id);
};

// Shared list query; whereSql decides the perspective
const findList = async (whereSql, values, { limit = 10, offset = 0 } = {}) => {
  const count = await pool.query(
    `SELECT COUNT(*) AS total ${REVIEW_FROM} WHERE ${whereSql}`,
    values,
  );
  const { rows } = await pool.query(
    `SELECT ${REVIEW_SELECT} ${REVIEW_FROM}
      WHERE ${whereSql}
      ORDER BY r.created_at DESC
      LIMIT ? OFFSET ?`,
    [...values, limit, offset],
  );
  return { reviews: rows, total: count.rows[0].total };
};

const findReceived = (userId, opts) => findList("r.reviewee_id = ?", [userId], opts);
const findGiven = (userId, opts) => findList("r.reviewer_id = ?", [userId], opts);

// Admin list: every review, newest first, with optional rating/search filters
const findAll = async ({ rating, search, limit = 10, offset = 0 } = {}) => {
  const params = [];
  let where = "TRUE";

  if (rating) {
    params.push(rating);
    where += ` AND r.rating = ?`;
  }
  if (search) {
    params.push(`%${search}%`);
    where += ` AND (rv.full_name LIKE ? OR re.full_name LIKE ?
              OR i.title LIKE ? OR r.comment LIKE ?)`;
    params.push(`%${search}%`, `%${search}%`, `%${search}%`);
  }

  const count = await pool.query(
    `SELECT COUNT(*) AS total ${REVIEW_FROM} WHERE ${where}`,
    params,
  );
  const { rows } = await pool.query(
    `SELECT ${REVIEW_SELECT} ${REVIEW_FROM}
       WHERE ${where}
       ORDER BY r.created_at DESC, r.id DESC
       LIMIT ? OFFSET ?`,
    [...params, limit, offset],
  );
  return { reviews: rows, total: count.rows[0].total };
};

const findByLoan = async (loanId) => {
  const { rows } = await pool.query(
    `SELECT ${REVIEW_SELECT} ${REVIEW_FROM} WHERE r.loan_id = ? ORDER BY r.created_at`,
    [loanId],
  );
  return rows;
};

// SQLite: ROUND returns a float already; no cast needed.
const getSummary = async (userId) => {
  const { rows } = await pool.query(
    `SELECT COUNT(*) AS total,
            COALESCE(ROUND(AVG(rating), 2), 0) AS average
     FROM reviews WHERE reviewee_id = ?`,
    [userId],
  );
  return rows[0];
};

// Admin moderation: remove an inappropriate review
const remove = async (id) => {
  const { rowCount } = await pool.query("DELETE FROM reviews WHERE id = ?", [id]);
  return rowCount > 0;
};

module.exports = {
  findLoan,
  findUser,
  findById,
  create,
  findReceived,
  findGiven,
  findAll,
  findByLoan,
  remove,
  getSummary,
};