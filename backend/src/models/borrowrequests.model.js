const { pool } = require("../config/db.config");

// SQLite: dates stored as YYYY-MM-DD TEXT (select directly), no to_char/casts.
// The JOINs bring in the item, the requester and the item's owner.

const REQUEST_SELECT = `
  br.id, br.item_id, br.requester_id,
  br.start_date, br.end_date,
  br.status, br.message, br.created_at, br.updated_at,
  i.title AS item_title, i.image_url AS item_image, i.owner_id,
  i.item_value, i.deposit_amount, i.per_day_charge,
  i.insurance_amount, i.insurance_type,
  req.full_name AS requester_name, req.avatar AS requester_avatar,
  own.full_name AS owner_name
`;

const REQUEST_FROM = `
  FROM borrow_requests br
  JOIN items i   ON i.id   = br.item_id
  JOIN users req ON req.id = br.requester_id
  JOIN users own ON own.id = i.owner_id
`;

// small item lookup so this module doesn't depends on the items model
const findItem = async (itemId) => {
  const { rows } = await pool.query(
    `SELECT id, title, owner_id, is_available,
            item_value, deposit_amount, per_day_charge,
            insurance_amount, insurance_type
       FROM items WHERE id = ?`,
    [itemId],
  );
  return rows[0];
};

const findById = async (id) => {
  const { rows } = await pool.query(
    `SELECT ${REQUEST_SELECT} ${REQUEST_FROM} WHERE br.id = ?`,
    [id],
  );
  return rows[0];
};

// create and insert in the tables
const create = async ({
  item_id,
  requester_id,
  start_date,
  end_date,
  message,
}) => {
  const { rows } = await pool.insert(
    `INSERT INTO borrow_requests (item_id, requester_id, start_date, end_date, message)
     VALUES (?, ?, ?, ?, ?)`,
    [item_id, requester_id, start_date, end_date, message],
  );
  return findById(rows[0].id); // re-read so the response includes the JOINed fields
};

// Same requester + same item + still pending = duplicate
const hasPendingDuplicate = async (itemId, requesterId) => {
  const { rows } = await pool.query(
    `SELECT 1 FROM borrow_requests
        WHERE item_id = ? AND requester_id = ? AND status = 'pending'
        LIMIT 1`,
    [itemId, requesterId],
  );
  return rows.length > 0;
};

// Do two date ranges overlaps? if A overlaps B when A.start <= B.end AND A.end >= B.start
// Only APPROVED requests blocks an item. excludeID lets approve() ignore itself.
const hasApprovedOverlap = async (itemID, start, end, excludeId = null) => {
  const { rows } = await pool.query(
    `SELECT 1 FROM borrow_requests WHERE item_id = ?
        AND status = 'approved'
        AND start_date <= ? AND end_date >= ?
        AND (? IS NULL OR id <> ?)
        LIMIT 1`,
    [itemID, end, start, excludeId, excludeId],
  );
  return rows.length > 0;
};

// Shared list query. whereSql decides the perspective (requester or owner)
const findList = async (
  whereSql,
  values,
  { status, limit = 10, offset = 0 } = {},
) => {
  const params = [...values];
  let where = whereSql;

  if (status) {
    params.push(status);
    where += ` AND br.status = ?`;
  }
  const count = await pool.query(
    `SELECT COUNT(*) AS total ${REQUEST_FROM} WHERE ${where}`,
    params,
  );
  const { rows } = await pool.query(
    `SELECT ${REQUEST_SELECT} ${REQUEST_FROM}
       WHERE ${where}
       ORDER BY br.created_at DESC
       LIMIT ? OFFSET ?`,
    [...params, limit, offset],
  );
  return { requests: rows, total: count.rows[0].total };
};

// Requests I sent
const findByRequester = (requesterId, opts) =>
  findList("br.requester_id = ?", [requesterId], opts);

const findByOwner = (ownerId, opts) =>
  findList("i.owner_id = ?", [ownerId], opts);

// Admin list: every request, newest first, with optional status/search
const findAll = async ({ status, search, limit = 10, offset = 0 } = {}) => {
  const params = [];
  let where = "TRUE";

  if (status) {
    params.push(status);
    where += ` AND br.status = ?`;
  }
  if (search) {
    params.push(`%${search}%`);
    where += ` AND (i.title LIKE ? OR req.full_name LIKE ? OR own.full_name LIKE ?)`;
    params.push(`%${search}%`, `%${search}%`);
  }

  const count = await pool.query(
    `SELECT COUNT(*) AS total ${REQUEST_FROM} WHERE ${where}`,
    params,
  );
  const { rows } = await pool.query(
    `SELECT ${REQUEST_SELECT} ${REQUEST_FROM}
       WHERE ${where}
       ORDER BY br.created_at DESC, br.id DESC
       LIMIT ? OFFSET ?`,
    [...params, limit, offset],
  );
  return { requests: rows, total: count.rows[0].total };
};

// Atomic status change: it only succeed if the row is STILL in 'fromStatus'.
// if two people click at the same time, only one UPDATE matches the WHERE.
const updateStatus = async (id, fromStatus, toStatus) => {
  const { rowCount } = await pool.query(
    `UPDATE borrow_requests SET status = ?, updated_at = datetime('now')
        WHERE id = ? AND status = ?`,
    [toStatus, id, fromStatus],
  );
  return rowCount > 0 ? findById(id) : undefined;
};

module.exports = {
  findItem,
  findById,
  create,
  hasPendingDuplicate,
  hasApprovedOverlap,
  findByRequester,
  findByOwner,
  findAll,
  updateStatus,
};