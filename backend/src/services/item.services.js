const path = require("path");
const Item = require("../models/items.model");
const AppError = require("../utils/appError");

const CONDITIONS = ["new", "like_new", "good", "fair", "poor"];
// How the lister's insurance amount is applied to a loan.
const INSURANCE_TYPES = ["per_loan", "per_day", "per_week"];

// multipart/form-data sends everything as strings, so "true" must become true
const toBool = (v) => {
  if (v === undefined || v === null || v === "") return undefined;
  return v === true || v === "true" || v === "1";
};

const clean = (v) =>
  v === undefined || v === null ? undefined : String(v).trim();

// What the item is worth. Drives the deposit (20%) and the insurance (5%/week),
// so it must be a plain, positive amount.
const parseValue = (v) => {
  if (v === undefined || v === null || v === "") return undefined;
  const n = Number(v);
  if (!Number.isFinite(n) || n < 0)
    throw new AppError("Item value must be a number of 0 or more", 400);
  if (n > 9999999.99)
    throw new AppError("Item value looks too large", 400);
  return Math.round(n * 100) / 100;
};

// A price the lister sets (deposit, per-day charge, insurance). Same shape as
// parseValue; kept as its own helper so the error message names the field.
const parsePrice = (v, label) => {
  if (v === undefined || v === null || v === "") return undefined;
  const n = Number(v);
  if (!Number.isFinite(n) || n < 0)
    throw new AppError(`${label} must be a number of 0 or more`, 400);
  if (n > 9999999.99)
    throw new AppError(`${label} looks too large`, 400);
  return Math.round(n * 100) / 100;
};

const parseInsuranceType = (v) => {
  if (v === undefined || v === null || v === "") return undefined;
  const type = String(v).trim().toLowerCase();
  if (!INSURANCE_TYPES.includes(type))
    throw new AppError(
      `Insurance type must be one of: ${INSURANCE_TYPES.join(", ")}`,
      400,
    );
  return type;
};

// The four prices a lister sets when they list an item.
const parsePricing = (body) => ({
  deposit_amount: parsePrice(body.deposit_amount, "Deposit amount"),
  per_day_charge: parsePrice(body.per_day_charge, "Per-day charge"),
  insurance_amount: parsePrice(body.insurance_amount, "Insurance amount"),
  insurance_type: parseInsuranceType(body.insurance_type),
});

// Validates fields that were provided. Used by both create and update.
const validate = (d) => {
  if (d.title !== undefined && (!d.title || d.title.length > 150))
    throw new AppError("Title is required (max 150 characters)", 400);
  if (d.category && d.category.length > 50)
    throw new AppError("Category max 50 characters", 400);
  if (d.condition && !CONDITIONS.includes(d.condition))
    throw new AppError(
      `Condition must be one of: ${CONDITIONS.join(", ")}`,
      400,
    );
  if (d.group_name && d.group_name.length > 100)
    throw new AppError("Group name max 100 characters", 400);
};

// Only the owner or an admin may change or delete an item
const assertCanModify = (item, user) => {
  if (item.owner_id !== user.id && user.role !== "admin")
    throw new AppError("You can only modify your own items", 403);
};

const createItem = async (user, body, imageUrl) => {
  const data = {
    title: clean(body.title),
    description: clean(body.description) || null,
    category: clean(body.category) || null,
    condition: clean(body.condition) || "good",
    is_group_item: toBool(body.is_group_item) ?? false,
    group_name: clean(body.group_name) || null,
    item_value: parseValue(body.item_value),
    ...parsePricing(body),
  };
  if (!data.title) throw new AppError("Title is required", 400);
  validate(data);

  if (data.is_group_item && !data.group_name)
    throw new AppError("Group name is required for group items", 400);
  if (!data.is_group_item) data.group_name = null;

  // Anything the lister left out stays 0 / 'per_loan', which the loan service
  // reads as "free of this charge" (with the legacy rate as fallback).
  return Item.create({
    ...data,
    image_url: imageUrl || null,
    owner_id: user.id, // from the JWT, so users can't create items for others
  });
};

const getItems = async (query, { ownerId } = {}) => {
  const page = Math.max(parseInt(query.page) || 1, 1);
  const limit = Math.min(Math.max(parseInt(query.limit) || 10, 1), 50);

  const { items, total } = await Item.findAll({
    search: clean(query.search),
    category: clean(query.category),
    condition: clean(query.condition),
    available: toBool(query.available),
    ownerId,
    limit,
    offset: (page - 1) * limit,
  });

  return { items, page, limit, total, totalPages: Math.ceil(total / limit) };
};

const getItem = async (id) => {
  const item = await Item.findById(id);
  if (!item) throw new AppError("Item not found", 404);
  return item;
};

// Returns { item, oldImage } so the controller can delete the replaced file
const updateItem = async (id, user, body, newImageUrl) => {
  const existing = await getItem(id);
  assertCanModify(existing, user);

  // A live loan owns the availability flag: it is switched back on by the
  // return transaction, not by hand while the item is still out.
  if (toBool(body.is_available) === true && (await Item.hasActiveLoan(id)))
    throw new AppError(
      "This item is on loan; it becomes available when the return is confirmed",
      409,
    );

  const data = {
    title: clean(body.title),
    description: clean(body.description),
    category: clean(body.category),
    condition: clean(body.condition),
    is_group_item: toBool(body.is_group_item),
    group_name: clean(body.group_name),
    is_available: toBool(body.is_available),
    item_value: parseValue(body.item_value),
    ...parsePricing(body),
  };
  validate(data);

  // Check the group rules against the final (merged) values
  const finalIsGroup = data.is_group_item ?? existing.is_group_item;
  const finalGroupName =
    data.group_name !== undefined ? data.group_name : existing.group_name;
  if (finalIsGroup && !finalGroupName)
    throw new AppError("Group name is required for group items", 400);
  if (!finalIsGroup) data.group_name = null;

  if (newImageUrl) data.image_url = newImageUrl;

  const item = await Item.update(id, data);
  return { item, oldImage: newImageUrl ? existing.image_url : null };
};

// Returns the image URL so the controller can delete the file
const deleteItem = async (id, user) => {
  const existing = await getItem(id);
  assertCanModify(existing, user);

  if (await Item.hasActiveLoan(id))
    throw new AppError("Cannot delete an item that is currently on loan", 409);

  await Item.remove(id);
  return existing.image_url;
};

// image_url is stored as "/uploads/items_images/<file>"; multer's deleteOldFile needs the filename
const filenameFromUrl = (url) => (url ? path.basename(url) : null);

module.exports = {
  createItem,
  getItems,
  getItem,
  updateItem,
  deleteItem,
  filenameFromUrl,
  CONDITIONS,
};

