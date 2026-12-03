const { pool } = require("../config/db.config");

const create = async ({ user_id, token_hash, expires_at }) => {
  // SQLite stores dates as TEXT; accept a Date or string.
  const value = expires_at instanceof Date ? expires_at.toISOString() : expires_at;
  await pool.query(
    `INSERT INTO refresh_tokens (user_id, token_hash, expires_at)
     VALUES (?, ?, ?)`,
    [user_id, token_hash, value],
  );
};

// Atomically revokes a token IF it is still valid.
// Returns the row on success, undefined if unknown / already revoked / expired.
// Being atomic means two simultaneous refreshes can't both succeed.
const revokeIfActive = async (token_hash) => {
  const { rowCount } = await pool.query(
    `UPDATE refresh_tokens
     SET revoked = 1
     WHERE token_hash = ? AND revoked = 0 AND expires_at > datetime('now')`,
    [token_hash],
  );
  if (rowCount === 0) return undefined;
  const { rows } = await pool.query(
    "SELECT user_id FROM refresh_tokens WHERE token_hash = ?",
    [token_hash],
  );
  return rows[0];
};

const revokeByHash = async (token_hash) => {
  await pool.query(
    "UPDATE refresh_tokens SET revoked = 1 WHERE token_hash = ?",
    [token_hash],
  );
};

const revokeAllForUser = async (user_id) => {
  await pool.query(
    "UPDATE refresh_tokens SET revoked = 1 WHERE user_id = ?",
    [user_id],
  );
};

// optional housekeeping, call occasionally
const deleteExpired = async () => {
  await pool.query("DELETE FROM refresh_tokens WHERE expires_at < datetime('now')");
};

module.exports = { create, revokeIfActive, revokeByHash, revokeAllForUser, deleteExpired };