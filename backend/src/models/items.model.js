const { pool } = require("../config/db.config");

// The prices the lister set for this item. They are copied onto the loan when
// it is created, so changing them later never touches a running loan.
const PRICING_SELECT = `
  COALESCE(i.item_value, 0)::float8 AS item_value,
  COALESCE(i.deposit_amount, 0)::float8 AS deposit_amount,
  COALESCE(i.per_day_charge, 0)::float8 AS per_day_charge,
  COALESCE(i.insurance_amount, 0)::float8 AS insurance_amount,
  i.insurance_type,
`;

const ITEM_SELECT = `
  i.id, i.title, i.description, i.image_url, i.category, i.condition,
  i.owner_id, i.is_group_item, i.group_name, i.is_available,
  i.created_at, i.updated_at,
  ${PRICING_SELECT}
  EXISTS (
    SELECT 1 FROM loans l
     WHERE l.item_id = i.id
       AND l.handed_over_at IS NOT NULL
       AND l.returned_at IS NULL
  ) AS is_on_loan,
  u.full_name AS owner_name, u.avatar AS owner_avatar
`;

// The loan that currently has this item out, if any. Only the dates and the
// borrower's name are exposed: enough for the item page to say when the item
// comes back, without leaking the payment state of somebody else's loan.
const findActiveLoan = async (itemId) => {
  const { rows } = await pool.query(
    `SELECT l.id,
            to_char(l.start_date, 'YYYY-MM-DD') AS start_date,
            to_char(l.end_date,   'YYYY-MM-DD') AS end_date,
            CASE
              WHEN l.status = 'overdue' OR l.end_date < CURRENT_DATE THEN 'overdue'
              ELSE 'on_loan'
            END AS stage,
            b.full_name AS borrower_name
        FROM loans l
        JOIN users b ON b.id = l.borrower_id
       WHERE l.item_id = $1
         AND l.handed_over_at IS NOT NULL
         AND l.returned_at IS NULL
       ORDER BY l.handed_over_at DESC
       LIMIT 1`,
    [itemId],
  );
  return rows[0] ?? null;
};

const findById = async (id) => {
  const { rows } = await pool.query(
    `SELECT ${ITEM_SELECT}
      FROM items i
      JOIN users u ON u.id = i.owner_id
      WHERE i.id = $1`,
    [id]
  );
  const item = rows[0];
  if (item) item.active_loan = await findActiveLoan(item.id);
  return item;
};

const create = async ({
  title, description, image_url, category, condition, item_value,
  deposit_amount, per_day_charge, insurance_amount, insurance_type,
  owner_id, is_group_item, group_name,
}) => {
  const { rows } = await pool.query(
    `INSERT INTO items
       (title, description, image_url, category, condition, owner_id, is_group_item, group_name,
        item_value, deposit_amount, per_day_charge, insurance_amount, insurance_type)
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
      RETURNING id`,
    [
      title, description, image_url, category, condition, owner_id, is_group_item, group_name,
      item_value ?? 0,
      deposit_amount ?? 0, per_day_charge ?? 0, insurance_amount ?? 0,
      insurance_type ?? "per_loan",
    ]
  );
  return findById(rows[0].id);
};

const findAll = async ({ search, category, condition, available, ownerId, limit, offset }) => {
  const where = [];
  const values = [];

  if (search) {
    values.push(`%${search}%`);
    where.push(`(i.title ILIKE $${values.length} OR i.description ILIKE $${values.length})`);
  }
  if (category) {
    values.push(category);
    where.push(`i.category = $${values.length}`);
  }
  if (condition) {
    values.push(condition);
    where.push(`i.condition = $${values.length}`);
  }
  if (available !== undefined) {
    values.push(available);
    where.push(`i.is_available = $${values.length}`);
  }
  if (ownerId) {
    values.push(ownerId);
    where.push(`i.owner_id = $${values.length}`);
  }

  const whereSql = where.length ? `WHERE ${where.join(" AND ")}` : "";

  const countResult = await pool.query(
    `SELECT COUNT(*)::int AS total FROM items i ${whereSql}`,
    values
  );

  const { rows } = await pool.query(
    `SELECT ${ITEM_SELECT}
      FROM items i
      JOIN users u ON u.id = i.owner_id
      ${whereSql}
      ORDER BY i.created_at DESC
      LIMIT $${values.length + 1} OFFSET $${values.length + 2}`,
    [...values, limit, offset]
  );

  return { items: rows, total: countResult.rows[0].total };
};

const UPDATABLE = [
  "title", "description", "image_url", "category", "condition",
  "is_group_item", "group_name", "is_available",
  "item_value", "deposit_amount", "per_day_charge", "insurance_amount", "insurance_type",
];

const update = async (id, data) => {
  const sets = [];
  const values = [];

  for (const field of UPDATABLE) {
    if (data[field] !== undefined) {
      values.push(data[field]);
      sets.push(`${field} = $${values.length}`);
    }
  }
  if (sets.length === 0) return findById(id);

  values.push(id);
  await pool.query(
    `UPDATE items SET ${sets.join(", ")} WHERE id = $${values.length}`,
    values
  );
  return findById(id);
};

const remove = async (id) => {
  await pool.query("DELETE FROM items WHERE id = $1", [id]);
};

const hasActiveLoan = async (id) => {
  const { rows } = await pool.query(
    "SELECT 1 FROM loans WHERE item_id = $1 AND status IN ('active', 'overdue') LIMIT 1",
    [id]
  );
  return rows.length > 0;
};

module.exports = { create, findById, findAll, update, remove, hasActiveLoan };