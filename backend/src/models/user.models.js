const { pool } = require("../config/db.config");

// SQLite: dates are TEXT, no to_char needed. Boolean stored as 0/1.

const create = async ({ full_name, email, password, avatar }) => {
  const { rows } = await pool.insert(
    `INSERT INTO users (full_name, email, password, avatar)
     VALUES (?, ?, ?, ?)`,
    [full_name, email, password, avatar],
  );
  return findById(rows[0].id);
};

const findByEmail = async (email) => {
  const { rows } = await pool.query(
    `SELECT id, full_name, email, avatar, role, wallet_balance, created_at, updated_at
     FROM users WHERE email = ?`,
    [email],
  );
  return rows[0];
};

// Includes the password hash (login only)
const findByEmailwithPassword = async (email) => {
  const { rows } = await pool.query(
    `SELECT * FROM users WHERE email = ?`,
    [email],
  );
  return rows[0];
};

const findById = async (id) => {
  const { rows } = await pool.query(
    `SELECT id, full_name, email, avatar, role, wallet_balance, created_at, updated_at
     FROM users WHERE id = ?`,
    [id],
  );
  return rows[0];
};

// by ID with password (change-password only)
const findByIdwithPassowrd = async (id) => {
  const { rows } = await pool.query(`SELECT * FROM users WHERE id = ?`, [id]);
  return rows[0];
};

// role lookup (admin support chat). ASC id so the result is deterministic.
const findByRole = async (role) => {
  const { rows } = await pool.query(
    `SELECT id, full_name, email, avatar, role, wallet_balance, created_at, updated_at
     FROM users WHERE role = ? ORDER BY id ASC LIMIT 1`,
    [role],
  );
  return rows[0];
};

const updateProfile = async (id, data) => {
  const { full_name, avatar } = data;
  await pool.query(
    `UPDATE users
     SET full_name = COALESCE(?, full_name),
         avatar = COALESCE(?, avatar),
         updated_at = datetime('now')
     WHERE id = ?`,
    [full_name ?? null, avatar ?? null, id],
  );
  return findById(id);
};

const updatePassword = async (id, newHash) => {
  await pool.query(
    `UPDATE users SET password = ?, updated_at = datetime('now') WHERE id = ?`,
    [newHash, id],
  );
};

// Admin list: every user, newest first, optional role / search filters.
const findAll = async ({ role, search, limit = 10, offset = 0 } = {}) => {
  const params = [];
  let where = "TRUE";

  if (role) {
    params.push(role);
    where += ` AND role = ?`;
  }
  if (search) {
    params.push(`%${search}%`);
    where += ` AND (full_name LIKE ? OR email LIKE ?)`;
    params.push(`%${search}%`);
  }

  const count = await pool.query(
    `SELECT COUNT(*) AS total FROM users WHERE ${where}`,
    params,
  );
  const { rows } = await pool.query(
    `SELECT id, full_name, email, avatar, role, wallet_balance, created_at, updated_at
       FROM users
      WHERE ${where}
      ORDER BY created_at DESC, id DESC
      LIMIT ? OFFSET ?`,
    [...params, limit, offset],
  );
  return { users: rows, total: count.rows[0].total };
};

// Admin: change a user's role (user <-> admin)
const updateRole = async (id, role) => {
  const { rowCount } = await pool.query(
    `UPDATE users SET role = ?, updated_at = datetime('now') WHERE id = ?`,
    [role, id],
  );
  return rowCount > 0 ? findById(id) : undefined;
};

// Admin: delete a user. Cascades to items/loans/requests/reviews/tokens.
const remove = async (id) => {
  const { rowCount } = await pool.query(`DELETE FROM users WHERE id = ?`, [id]);
  return rowCount > 0;
};

module.exports = {
  create,
  findByEmail,
  findByEmailwithPassword,
  findById,
  findByIdwithPassowrd,
  findByRole,
  updateProfile,
  updatePassword,
  findAll,
  updateRole,
  remove,
};