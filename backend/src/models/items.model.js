const { pool } = require("../config/db.config");

// SQLite: booleans are 0/1, dates are TEXT, no casts needed.

const ITEM_SELECT = `
    i.id, i.title, i.description, i.category, i.condition, i.image_url,
    i.is_group_item, i.group_name, i.is_available, i.owner_id,
    i.item_value, i.deposit_amount, i.per_day_charge,
    i.insurance_amount, i.insurance_type,
    i.created_at, i.updated_at,
    u.full_name AS owner_name, u.avatar AS owner_avatar
`;

const ITEM_FROM = `
  FROM items i
  JOIN users u ON u.id = i.owner_id
`;

const toBool = (v) => (v ? 1 : 0);

const formatItem = (row) =>
  row
    ? {
        ...row,
        is_group_item: Boolean(row.is_group_item),
        is_available: Boolean(row.is_available),
      }
    : row;

const create = async ({
  title,
  description,
  category,
  condition,
  image_url,
  is_group_item,
  group_name,
  owner_id,
  item_value,
  deposit_amount,
  per_day_charge,
  insurance_amount,
  insurance_type,
}) => {
  const { rows } = await pool.insert(
    `INSERT INTO items
       (title, description, category, condition, image_url, is_group_item, group_name,
        owner_id, item_value, deposit_amount, per_day_charge, insurance_amount, insurance_type)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [
      title,
      description ?? null,
      category ?? null,
      condition ?? "good",
      image_url ?? null,
      toBool(is_group_item),
      group_name ?? null,
      owner_id,
      item_value ?? 0,
      deposit_amount ?? 0,
      per_day_charge ?? 0,
      insurance_amount ?? 0,
      insurance_type ?? "per_loan",
    ],
  );
  return findById(rows[0].id);
};

const findById = async (id) => {
  const { rows } = await pool.query(
    `SELECT ${ITEM_SELECT} ${ITEM_FROM} WHERE i.id = ?`,
    [id],
  );
  return formatItem(rows[0]);
};

const findAll = async ({
  search,
  category,
  condition,
  available,
  ownerId,
  limit = 10,
  offset = 0,
} = {}) => {
  const params = [];
  let where = "TRUE";

  if (search) {
    params.push(`%${search}%`);
    where += ` AND (i.title LIKE ? OR i.description LIKE ?)`;
    params.push(`%${search}%`);
  }
  if (category) {
    params.push(category);
    where += ` AND i.category = ?`;
  }
  if (condition) {
    params.push(condition);
    where += ` AND i.condition = ?`;
  }
  if (available !== undefined) {
    params.push(toBool(available));
    where += ` AND i.is_available = ?`;
  }
  if (ownerId) {
    params.push(ownerId);
    where += ` AND i.owner_id = ?`;
  }

  const count = await pool.query(
    `SELECT COUNT(*) AS total ${ITEM_FROM} WHERE ${where}`,
    params,
  );
  const { rows } = await pool.query(
    `SELECT ${ITEM_SELECT} ${ITEM_FROM}
       WHERE ${where}
       ORDER BY i.created_at DESC
       LIMIT ? OFFSET ?`,
    [...params, limit, offset],
  );
  return { items: rows.map(formatItem), total: count.rows[0].total };
};

// Only the owner or an admin may change or delete an item
const update = async (id, data) => {
  const fields = [];
  const params = [];

  const map = {
    title: "title",
    description: "description",
    category: "category",
    condition: "condition",
    image_url: "image_url",
    group_name: "group_name",
    item_value: "item_value",
    deposit_amount: "deposit_amount",
    per_day_charge: "per_day_charge",
    insurance_amount: "insurance_amount",
    insurance_type: "insurance_type",
  };

  for (const [key, col] of Object.entries(map)) {
    if (data[key] !== undefined) {
      params.push(data[key]);
      fields.push(`${col} = ?`);
    }
  }
  // is_group_item and is_available are stored as 0/1
  if (data.is_group_item !== undefined) {
    params.push(toBool(data.is_group_item));
    fields.push("is_group_item = ?");
  }
  if (data.is_available !== undefined) {
    params.push(toBool(data.is_available));
    fields.push("is_available = ?");
  }

  if (fields.length === 0) return findById(id);

  params.push(id);
  await pool.query(
    `UPDATE items SET ${fields.join(", ")}, updated_at = datetime('now') WHERE id = ?`,
    params,
  );
  return findById(id);
};

const remove = async (id) => {
  const { rowCount } = await pool.query(`DELETE FROM items WHERE id = ?`, [id]);
  return rowCount > 0;
};

const hasActiveLoan = async (itemId) => {
  const { rows } = await pool.query(
    `SELECT 1 FROM loans
      WHERE item_id = ? AND handed_over_at IS NOT NULL AND returned_at IS NULL
      LIMIT 1`,
    [itemId],
  );
  return rows.length > 0;
};

module.exports = {
  create,
  findById,
  findAll,
  update,
  remove,
  hasActiveLoan,
};