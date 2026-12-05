// Cloudflare Worker REST API for BorrowCircle (backed by Cloudflare D1).
// Mirrors the Express backend routes (/api/users, /api/admin, /api/items,
// /api/requests, /api/loans, /api/reviews, /api/chats) so both the React
// admin dashboard and the Flutter mobile app work against D1.

const ACCESS_TTL_SEC = 15 * 60; // 15m
const REFRESH_TTL_SEC = 7 * 24 * 60 * 60; // 7d
const DEFAULT_ACCESS_SECRET = "borrow-circle-d1-access-secret-2026";
const DEFAULT_REFRESH_SECRET = "borrow-circle-d1-refresh-secret-2026";

const ROLES = ["user", "admin"];
const CONDITIONS = ["new", "like_new", "good", "fair", "poor"];
const INSURANCE_TYPES = ["per_loan", "per_day", "per_week"];
const REQUEST_STATUSES = ["pending", "approved", "rejected", "cancelled"];
const LOAN_STATUSES = ["active", "overdue", "returned"];
const LOAN_STAGES = ["awaiting_handover", "on_loan", "overdue", "returned"];
const PAYMENT_METHODS = ["wallet", "card", "bank"];
const CHAT_STAGES = ["awaiting_handover", "on_loan", "overdue"];
const STUDENT_ID_STATUSES = ["unverified", "pending", "verified", "rejected"];
const DISPUTE_REASONS = ["item_damaged", "not_returned", "missing_parts", "other"];
const DISPUTE_RESOLUTIONS = ["refund_deposit", "forfeit_deposit", "partial_refund", "dismissed"];
const ITEM_SORTS = ["newest", "most_borrowed", "price_asc", "price_desc"];

const DEPOSIT_RATE = 0.2;
const INSURANCE_RATE = 0.05;
const DAYS_PER_WEEK = 7;
const MAX_DAYS = 30;
const MAX_MESSAGE_TEXT = 5000;

class HttpError extends Error {
  constructor(message, status = 400, code = null) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

// ---- CORS & response helpers ----

function buildCors(request) {
  const origin = request.headers.get("Origin");
  return {
    "Access-Control-Allow-Origin": origin || "*",
    "Access-Control-Allow-Credentials": "true",
    "Access-Control-Allow-Methods": "GET,POST,PUT,PATCH,DELETE,OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type,Authorization",
    Vary: "Origin",
  };
}

function jsonResponse(data, status = 200, cors = {}, extraHeaders = []) {
  const headers = new Headers(cors);
  headers.set("Content-Type", "application/json; charset=utf-8");
  for (const [k, v] of extraHeaders) {
    headers.append(k, v);
  }
  return new Response(JSON.stringify(data), { status, headers });
}

// ---- crypto / JWT helpers ----

const encoder = new TextEncoder();

async function sha256Hex(value) {
  const buf = await crypto.subtle.digest("SHA-256", encoder.encode(String(value)));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function base64UrlEncode(bytes) {
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function base64UrlDecode(str) {
  const padded = str.replace(/-/g, "+").replace(/_/g, "/") + "===".slice((str.length + 3) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

async function hmacKey(secret, usage) {
  return crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    [usage],
  );
}

async function signJwt(payload, secret, ttlSeconds) {
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: "HS256", typ: "JWT" };
  const body = { ...payload, iat: now, exp: now + ttlSeconds };
  const h = base64UrlEncode(encoder.encode(JSON.stringify(header)));
  const b = base64UrlEncode(encoder.encode(JSON.stringify(body)));
  const data = `${h}.${b}`;
  const key = await hmacKey(secret, "sign");
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", key, encoder.encode(data)));
  return `${data}.${base64UrlEncode(sig)}`;
}

async function verifyJwt(token, secret) {
  try {
    const parts = String(token || "").split(".");
    if (parts.length !== 3) return { ok: false, expired: false };
    const [h, b, s] = parts;
    const key = await hmacKey(secret, "verify");
    const valid = await crypto.subtle.verify(
      "HMAC",
      key,
      base64UrlDecode(s),
      encoder.encode(`${h}.${b}`),
    );
    if (!valid) return { ok: false, expired: false };
    const payload = JSON.parse(new TextDecoder().decode(base64UrlDecode(b)));
    const now = Math.floor(Date.now() / 1000);
    if (payload.exp && payload.exp < now) {
      return { ok: false, expired: true, payload };
    }
    return { ok: true, expired: false, payload };
  } catch {
    return { ok: false, expired: false };
  }
}

function parseCookies(request) {
  const raw = request.headers.get("Cookie") || "";
  const out = {};
  for (const part of raw.split(";")) {
    const idx = part.indexOf("=");
    if (idx === -1) continue;
    const name = part.slice(0, idx).trim();
    const val = part.slice(idx + 1).trim();
    if (name) {
      try {
        out[name] = decodeURIComponent(val);
      } catch {
        out[name] = val;
      }
    }
  }
  return out;
}

function buildCookieHeaders(url, accessToken, refreshToken) {
  const secure = url.protocol === "https:";
  const attrs = secure ? "HttpOnly; SameSite=None; Secure" : "HttpOnly; SameSite=Lax";
  return [
    ["Set-Cookie", `accessToken=${accessToken}; Path=/; Max-Age=${ACCESS_TTL_SEC}; ${attrs}`],
    ["Set-Cookie", `refreshToken=${refreshToken}; Path=/api/users; Max-Age=${REFRESH_TTL_SEC}; ${attrs}`],
  ];
}

function clearCookieHeaders(url) {
  const secure = url.protocol === "https:";
  const attrs = secure ? "HttpOnly; SameSite=None; Secure" : "HttpOnly; SameSite=Lax";
  return [
    ["Set-Cookie", `accessToken=; Path=/; Max-Age=0; ${attrs}`],
    ["Set-Cookie", `refreshToken=; Path=/api/users; Max-Age=0; ${attrs}`],
  ];
}

// ---- parsing / validation helpers ----

async function readBody(request) {
  const ct = (request.headers.get("Content-Type") || "").toLowerCase();
  if (ct.includes("multipart/form-data")) {
    const fd = await request.formData();
    const body = { _files: {} };
    for (const [k, v] of fd.entries()) {
      if (typeof v === "string") {
        body[k] = v;
      } else if (v && typeof v.arrayBuffer === "function" && v.size > 0) {
        body._files[k] = v;
      }
    }
    return body;
  }
  if (ct.includes("application/json")) {
    try {
      const parsed = await request.json();
      return parsed && typeof parsed === "object" ? parsed : {};
    } catch {
      return {};
    }
  }
  const text = await request.text();
  if (!text) return {};
  try {
    return JSON.parse(text);
  } catch {
    return {};
  }
}

function parseId(value, label = "id") {
  const n = Number(value);
  if (!Number.isInteger(n) || n <= 0) throw new HttpError(`Invalid ${label}`, 400);
  return n;
}

function pageParams(url, defaultLimit = 20) {
  const page = Math.max(parseInt(url.searchParams.get("page"), 10) || 1, 1);
  const limit = Math.min(Math.max(parseInt(url.searchParams.get("limit"), 10) || defaultLimit, 1), 50);
  return { page, limit, offset: (page - 1) * limit };
}

function paginated(key, rows, total, { page, limit }) {
  return {
    [key]: rows,
    page,
    limit,
    total,
    totalPages: Math.ceil(total / limit),
    has_more: page * limit < total,
  };
}

function clean(v) {
  return v === undefined || v === null || String(v).trim() === "" ? undefined : String(v).trim();
}

function toBoolParam(v) {
  if (v === undefined || v === null || v === "") return undefined;
  const s = String(v).toLowerCase();
  if (s === "true" || s === "1") return true;
  if (s === "false" || s === "0") return false;
  throw new HttpError("Invalid boolean filter", 400);
}

function oneOf(value, allowed, label) {
  if (value === undefined || value === null || value === "") return undefined;
  const v = String(value);
  if (!allowed.includes(v)) {
    throw new HttpError(`${label} must be one of: ${allowed.join(", ")}`, 400);
  }
  return v;
}

const round2 = (n) => Math.round((Number(n) + Number.EPSILON) * 100) / 100;

function isValidDate(s) {
  if (typeof s !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  const d = new Date(`${s}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === s;
}

function todayString() {
  return new Date().toISOString().slice(0, 10);
}

function daysBetween(a, b) {
  const pa = a.split("-").map(Number);
  const pb = b.split("-").map(Number);
  return (Date.UTC(pb[0], pb[1] - 1, pb[2]) - Date.UTC(pa[0], pa[1] - 1, pa[2])) / 86400000;
}

function durationDays(start, end) {
  const a = String(start || "").split("-").map(Number);
  const b = String(end || "").split("-").map(Number);
  if (a.length !== 3 || b.length !== 3 || a.some(Number.isNaN) || b.some(Number.isNaN)) return 0;
  return (Date.UTC(b[0], b[1] - 1, b[2]) - Date.UTC(a[0], a[1] - 1, a[2])) / 86400000 + 1;
}

function generateHandoverCode() {
  const arr = new Uint32Array(1);
  crypto.getRandomValues(arr);
  return String(arr[0] % 1000000).padStart(6, "0");
}

function randomHex4() {
  const arr = new Uint16Array(1);
  crypto.getRandomValues(arr);
  return arr[0].toString(16).toUpperCase().padStart(4, "0");
}

// ---- row normalizers (SQLite 0/1 -> JS boolean) ----

function normalizeItem(row) {
  if (!row) return row;
  return {
    ...row,
    is_group_item: Boolean(row.is_group_item),
    is_available: Boolean(row.is_available),
    is_on_loan: Boolean(row.is_on_loan),
    owner_verified: Boolean(row.owner_verified),
    is_exam_essential: Boolean(row.is_exam_essential),
    is_featured: Boolean(row.is_featured),
    item_value: Number(row.item_value ?? 0),
    deposit_amount: Number(row.deposit_amount ?? 0),
    per_day_charge: Number(row.per_day_charge ?? 0),
    insurance_amount: Number(row.insurance_amount ?? 0),
    min_borrower_rating: Number(row.min_borrower_rating ?? 0),
    borrow_count: Number(row.borrow_count ?? 0),
  };
}

function normalizeRequest(row) {
  if (!row) return row;
  return {
    ...row,
    loan_id: row.loan_id ? Number(row.loan_id) : null,
    item_value: Number(row.item_value ?? 0),
    deposit_amount: Number(row.deposit_amount ?? 0),
    per_day_charge: Number(row.per_day_charge ?? 0),
    insurance_amount: Number(row.insurance_amount ?? 0),
  };
}

function normalizeLoan(row) {
  if (!row) return row;
  return {
    ...row,
    item_value: Number(row.item_value ?? 0),
    deposit_amount: Number(row.deposit_amount ?? 0),
    insurance_amount: Number(row.insurance_amount ?? 0),
    per_day_charge: Number(row.per_day_charge ?? 0),
    rental_days: Number(row.rental_days ?? 0),
    rental_total: Number(row.rental_total ?? 0),
    late_days: Number(row.late_days ?? 0),
    late_fee: Number(row.late_fee ?? 0),
    deposit_paid: Boolean(row.deposit_paid),
    insurance_paid: Boolean(row.insurance_paid),
    rental_paid: Boolean(row.rental_paid),
    deposit_refunded: Boolean(row.deposit_refunded),
    deposit_forfeited: Boolean(row.deposit_forfeited),
  };
}

function toUtcIso(value) {
  if (value === null || value === undefined) return value;
  const s = String(value).trim();
  if (!s) return s;
  if (/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}(\.\d+)?$/.test(s)) {
    return `${s.replace(" ", "T")}Z`;
  }
  if (/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?$/.test(s)) {
    return `${s}Z`;
  }
  return s;
}

function normalizeMessage(row) {
  if (!row) return row;
  return {
    ...row,
    is_read: Boolean(row.is_read),
    created_at: toUtcIso(row.created_at),
  };
}

function normalizeConversation(row, canSend = true) {
  if (!row) return row;
  return {
    ...row,
    created_at: toUtcIso(row.created_at),
    updated_at: toUtcIso(row.updated_at),
    last_message_at: toUtcIso(row.last_message_at),
    can_send: Boolean(canSend),
  };
}

function presentLoan(loan, user) {
  const norm = normalizeLoan(loan);
  const { handover_code, ...rest } = norm;
  if (
    (user.id === norm.owner_id && norm.stage === "awaiting_handover") ||
    user.role === "admin"
  ) {
    rest.handover_code = handover_code;
  }
  return rest;
}

const IMAGE_MIME_BY_EXT = {
  jpg: "image/jpeg",
  jpeg: "image/jpeg",
  png: "image/png",
  gif: "image/gif",
  webp: "image/webp",
};

const EXT_BY_MIME = {
  "image/jpeg": "jpg",
  "image/jpg": "jpg",
  "image/png": "png",
  "image/gif": "gif",
  "image/webp": "webp",
};

function bytesToBase64(bytes) {
  let binary = "";
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}

function base64ToBytes(b64) {
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

async function storeUploadedImage(env, file, folder) {
  if (!file || typeof file.arrayBuffer !== "function") return null;
  if (file.size > 1400000) {
    throw new HttpError("Image is too large (max 1.4 MB)", 413);
  }
  const rawName = String(file.name || "").toLowerCase();
  const extFromName = rawName.includes(".") ? rawName.split(".").pop() : "";
  const rawType = String(file.type || "").toLowerCase().split(";")[0].trim();
  const mimeType =
    EXT_BY_MIME[rawType]
      ? (rawType === "image/jpg" ? "image/jpeg" : rawType)
      : IMAGE_MIME_BY_EXT[extFromName] || null;
  if (!mimeType) {
    throw new HttpError("Only JPG, PNG, GIF, or WEBP images are allowed", 400);
  }
  const ext = EXT_BY_MIME[mimeType];
  const id = `${Date.now()}-${randomHex4()}${randomHex4()}.${ext}`;
  const bytes = new Uint8Array(await file.arrayBuffer());
  const data = bytesToBase64(bytes);

  await env.DB.prepare(
    "INSERT INTO media_files (id, folder, mime_type, data) VALUES (?, ?, ?, ?)",
  )
    .bind(id, folder, mimeType, data)
    .run();

  if (folder === "items_images") return `/uploads/items_images/${id}`;
  if (folder === "student_ids") return `/uploads/student_ids/${id}`;
  if (folder === "loan_evidence") return `/uploads/loan_evidence/${id}`;
  return id;
}

// ---- pricing helpers ----

function calculateLoanCharges(item = {}, startDate, endDate) {
  const itemValue = Math.max(0, round2(Number(item.item_value) || 0));
  const days = Math.max(1, durationDays(startDate, endDate) || 1);

  const setDeposit = Math.max(0, round2(Number(item.deposit_amount) || 0));
  const setPerDay = Math.max(0, round2(Number(item.per_day_charge) || 0));
  const setInsurance = Math.max(0, round2(Number(item.insurance_amount) || 0));
  const insuranceType = String(item.insurance_type || "per_loan");

  const depositAmount = setDeposit > 0 ? setDeposit : round2(itemValue * DEPOSIT_RATE);
  const rentalTotal = round2(setPerDay * days);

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
    const weeks = Math.max(1, Math.ceil(days / DAYS_PER_WEEK));
    insuranceAmount = round2(itemValue * INSURANCE_RATE * weeks);
    insuranceBasis = "per_week";
  }

  const weeks = Math.max(1, Math.ceil(days / DAYS_PER_WEEK));
  return {
    item_value: itemValue,
    duration_days: days,
    weeks,
    deposit_amount_set: setDeposit,
    per_day_charge_set: setPerDay,
    insurance_amount_set: setInsurance,
    insurance_type: insuranceType,
    insurance_basis: insuranceBasis,
    deposit_amount: depositAmount,
    per_day_charge: setPerDay,
    rental_days: days,
    rental_total: rentalTotal,
    insurance_amount: insuranceAmount,
    total_amount: round2(depositAmount + rentalTotal + insuranceAmount),
  };
}

function presentCharges(loan) {
  return {
    item_value: Number(loan.item_value ?? 0),
    deposit_amount: Number(loan.deposit_amount ?? 0),
    insurance_amount: Number(loan.insurance_amount ?? 0),
    per_day_charge: Number(loan.per_day_charge ?? 0),
    rental_days: Number(loan.rental_days ?? 0),
    rental_total: Number(loan.rental_total ?? 0),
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
    amount_due: round2(
      (loan.deposit_paid ? 0 : Number(loan.deposit_amount ?? 0)) +
        (loan.insurance_paid ? 0 : Number(loan.insurance_amount ?? 0)) +
        (loan.rental_paid ? 0 : Number(loan.rental_total ?? 0)),
    ),
  };
}

// ---- auth middleware ----

async function issueSession(env, user) {
  const accessSecret = env.JWT_ACCESS_SECRET || DEFAULT_ACCESS_SECRET;
  const refreshSecret = env.JWT_REFRESH_SECRET || DEFAULT_REFRESH_SECRET;
  const accessToken = await signJwt(
    { id: user.id, email: user.email, role: user.role },
    accessSecret,
    ACCESS_TTL_SEC,
  );
  const refreshToken = await signJwt(
    { id: user.id, jti: crypto.randomUUID() },
    refreshSecret,
    REFRESH_TTL_SEC,
  );
  const tokenHash = await sha256Hex(refreshToken);
  const expiresAt = new Date(Date.now() + REFRESH_TTL_SEC * 1000).toISOString();
  await env.DB.prepare(
    "INSERT INTO refresh_tokens (user_id, token, expires_at, revoked) VALUES (?, ?, ?, 0)",
  )
    .bind(user.id, tokenHash, expiresAt)
    .run();
  return { accessToken, refreshToken };
}

async function requireAuth(request, env) {
  const cookies = parseCookies(request);
  const authHeader = request.headers.get("Authorization") || "";
  const bearer = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : null;
  const token = cookies.accessToken || bearer;
  if (!token) throw new HttpError("Not authenticated", 401);

  const accessSecret = env.JWT_ACCESS_SECRET || DEFAULT_ACCESS_SECRET;
  const verified = await verifyJwt(token, accessSecret);
  if (!verified.ok) {
    if (verified.expired) {
      throw new HttpError("Access token expired", 401, "TOKEN_EXPIRED");
    }
    throw new HttpError("Invalid token", 401);
  }

  const user = await env.DB.prepare(
    `SELECT id, full_name, email, role, avatar,
            student_id_url, COALESCE(student_id_status, 'unverified') AS student_id_status,
            COALESCE(overdue_strikes, 0) AS overdue_strikes,
            COALESCE(is_banned, 0) AS is_banned, ban_reason,
            created_at, updated_at
       FROM users WHERE id = ?`,
  )
    .bind(verified.payload.id)
    .first();
  if (!user) throw new HttpError("Not authenticated", 401);
  return { ...user, is_banned: Boolean(user.is_banned) };
}

function requireNotBanned(user) {
  if (user?.is_banned) {
    throw new HttpError(
      user.ban_reason ? `Account restricted: ${user.ban_reason}` : "Account restricted due to repeated overdue/safety violations",
      403,
    );
  }
}

async function computeTrustProfile(env, userId) {
  const userRow = await env.DB.prepare(
    `SELECT id, full_name, email, avatar,
            COALESCE(student_id_status, 'unverified') AS student_id_status,
            COALESCE(overdue_strikes, 0) AS overdue_strikes,
            COALESCE(is_banned, 0) AS is_banned
       FROM users WHERE id = ?`,
  )
    .bind(userId)
    .first();
  if (!userRow) return null;
  const rev = await env.DB.prepare(
    "SELECT COUNT(*) AS review_count, COALESCE(ROUND(AVG(rating), 2), 0) AS avg_rating FROM reviews WHERE reviewee_id = ?",
  )
    .bind(userId)
    .first();
  const loanStats = await env.DB.prepare(
    `SELECT COUNT(*) AS completed_loans,
            SUM(CASE WHEN COALESCE(late_days, 0) = 0 AND status = 'returned' THEN 1 ELSE 0 END) AS on_time_returns
       FROM loans
      WHERE borrower_id = ? AND returned_at IS NOT NULL`,
  )
    .bind(userId)
    .first();
  const completed = Number(loanStats?.completed_loans ?? 0);
  const onTime = Number(loanStats?.on_time_returns ?? 0);
  const onTimeRate = completed > 0 ? Math.round((onTime / completed) * 100) : 100;
  const avgRating = Number(rev?.avg_rating ?? 0);
  const reviewCount = Number(rev?.review_count ?? 0);
  const verifiedBonus = userRow.student_id_status === "verified" ? 15 : 5;
  const ratingScore = reviewCount > 0 ? (avgRating / 5) * 45 : 32;
  const returnScore = (onTimeRate / 100) * 40;
  const strikePenalty = Number(userRow.overdue_strikes ?? 0) * 15;
  const trustScore = Math.max(0, Math.min(100, Math.round(verifiedBonus + ratingScore + returnScore - strikePenalty)));
  return {
    user_id: userRow.id,
    full_name: userRow.full_name,
    student_id_status: userRow.student_id_status,
    verified_email: Boolean(userRow.email),
    overdue_strikes: Number(userRow.overdue_strikes ?? 0),
    is_banned: Boolean(userRow.is_banned),
    completed_loans: completed,
    on_time_returns: onTime,
    on_time_rate: onTimeRate,
    avg_rating: avgRating,
    review_count: reviewCount,
    trust_score: trustScore,
  };
}

function requireAdmin(user) {
  if (user.role !== "admin") throw new HttpError("Forbidden", 403);
}

// ---- shared SQL queries ----

const ITEM_SELECT = `
  i.id, i.title, i.description, i.image_url, i.category, i.condition,
  i.owner_id, i.is_group_item, i.group_name, i.is_available,
  i.created_at, i.updated_at,
  COALESCE(i.item_value, 0) AS item_value,
  COALESCE(i.deposit_amount, 0) AS deposit_amount,
  COALESCE(i.per_day_charge, 0) AS per_day_charge,
  COALESCE(i.insurance_amount, 0) AS insurance_amount,
  i.insurance_type,
  COALESCE(i.min_borrower_rating, 0) AS min_borrower_rating,
  i.pickup_zone,
  COALESCE(i.is_exam_essential, 0) AS is_exam_essential,
  COALESCE(i.is_featured, 0) AS is_featured,
  i.sponsor_label,
  (SELECT COUNT(*) FROM loans l2 WHERE l2.item_id = i.id) AS borrow_count,
  CASE WHEN COALESCE(u.student_id_status, 'unverified') = 'verified' THEN 1 ELSE 0 END AS owner_verified,
  EXISTS (
    SELECT 1 FROM loans l
    WHERE l.item_id = i.id AND l.handed_over_at IS NOT NULL AND l.returned_at IS NULL
  ) AS is_on_loan,
  u.full_name AS owner_name, u.avatar AS owner_avatar
`;

async function findItemById(env, id) {
  const row = await env.DB.prepare(
    `SELECT ${ITEM_SELECT} FROM items i JOIN users u ON u.id = i.owner_id WHERE i.id = ?`,
  )
    .bind(id)
    .first();
  if (!row) return null;
  const item = normalizeItem(row);
  const activeLoan = await env.DB.prepare(
    `SELECT l.id,
            substr(l.start_date, 1, 10) AS start_date,
            substr(l.end_date, 1, 10) AS end_date,
            CASE WHEN l.status = 'overdue' OR l.end_date < date('now') THEN 'overdue' ELSE 'on_loan' END AS stage,
            b.full_name AS borrower_name
       FROM loans l
       JOIN users b ON b.id = l.borrower_id
      WHERE l.item_id = ? AND l.handed_over_at IS NOT NULL AND l.returned_at IS NULL
      ORDER BY l.handed_over_at DESC
      LIMIT 1`,
  )
    .bind(id)
    .first();
  item.active_loan = activeLoan ?? null;
  return item;
}

const REQUEST_SELECT = `
  br.id, br.item_id, br.requester_id,
  substr(br.start_date, 1, 10) AS start_date,
  substr(br.end_date, 1, 10) AS end_date,
  br.status, br.message, br.created_at, br.updated_at,
  rl.id AS loan_id,
  i.title AS item_title, i.image_url AS item_image, i.owner_id,
  COALESCE(i.item_value, 0) AS item_value,
  COALESCE(i.deposit_amount, 0) AS deposit_amount,
  COALESCE(i.per_day_charge, 0) AS per_day_charge,
  COALESCE(i.insurance_amount, 0) AS insurance_amount,
  i.insurance_type,
  req.full_name AS requester_name, req.avatar AS requester_avatar,
  own.full_name AS owner_name
`;

const REQUEST_FROM = `
  FROM borrow_requests br
  JOIN items i ON i.id = br.item_id
  JOIN users req ON req.id = br.requester_id
  JOIN users own ON own.id = i.owner_id
  LEFT JOIN loans rl ON rl.request_id = br.id
`;

async function findRequestById(env, id) {
  const row = await env.DB.prepare(`SELECT ${REQUEST_SELECT} ${REQUEST_FROM} WHERE br.id = ?`)
    .bind(id)
    .first();
  return normalizeRequest(row);
}

const LOAN_SELECT = `
  l.id, l.request_id, l.item_id, l.borrower_id, l.owner_id, l.handover_code,
  substr(l.start_date, 1, 10) AS start_date,
  substr(l.end_date, 1, 10) AS end_date,
  l.status, l.handed_over_at, l.returned_at, l.created_at, l.updated_at,
  COALESCE(l.deposit_amount, 0) AS deposit_amount,
  COALESCE(l.insurance_amount, 0) AS insurance_amount,
  COALESCE(l.per_day_charge, 0) AS per_day_charge,
  COALESCE(l.rental_days, 0) AS rental_days,
  COALESCE(l.rental_total, 0) AS rental_total,
  l.rental_paid, l.rental_paid_at, l.rental_method, l.rental_reference,
  l.deposit_paid, l.insurance_paid, l.deposit_refunded,
  l.deposit_paid_at, l.insurance_paid_at, l.deposit_refunded_at,
  l.deposit_method, l.insurance_method,
  l.deposit_reference, l.insurance_reference, l.refund_reference,
  l.handover_photo_url, l.return_photo_url,
  COALESCE(l.late_days, 0) AS late_days,
  COALESCE(l.late_fee, 0) AS late_fee,
  COALESCE(l.deposit_forfeited, 0) AS deposit_forfeited,
  COALESCE(i.item_value, 0) AS item_value,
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

async function markOverdueLoans(env) {
  await env.DB.prepare(
    `UPDATE loans
        SET status = 'overdue',
            late_days = MAX(1, CAST(julianday(date('now')) - julianday(substr(end_date, 1, 10)) AS INTEGER)),
            late_fee = ROUND(
              MAX(1, CAST(julianday(date('now')) - julianday(substr(end_date, 1, 10)) AS INTEGER)) *
              CASE
                WHEN COALESCE(per_day_charge, 0) > 0 THEN per_day_charge
                ELSE MAX(10, ROUND(COALESCE(deposit_amount, 0) * 0.25, 2))
              END,
              2
            ),
            deposit_forfeited = CASE
              WHEN MAX(1, CAST(julianday(date('now')) - julianday(substr(end_date, 1, 10)) AS INTEGER)) >= 3
                   AND deposit_paid = 1 AND deposit_refunded = 0 THEN 1
              ELSE COALESCE(deposit_forfeited, 0)
            END,
            updated_at = datetime('now')
      WHERE status IN ('active', 'overdue')
        AND handed_over_at IS NOT NULL
        AND returned_at IS NULL
        AND substr(end_date, 1, 10) < date('now')`,
  ).run();
}

async function ensureLoanHandoverCode(env, row) {
  if (!row || row.stage !== "awaiting_handover") return row;
  if (/^\d{6}$/.test(String(row.handover_code || "").trim())) return row;
  const code = generateHandoverCode();
  await env.DB.prepare(
    "UPDATE loans SET handover_code = ?, updated_at = datetime('now') WHERE id = ? AND handed_over_at IS NULL",
  )
    .bind(code, row.id)
    .run();
  row.handover_code = code;
  return row;
}

async function findLoanById(env, id) {
  const row = await env.DB.prepare(
    `SELECT ${LOAN_SELECT} ${LOAN_FROM} WHERE l.id = ?`,
  )
    .bind(id)
    .first();
  return ensureLoanHandoverCode(env, row || null);
}

const REVIEW_SELECT = `
  r.id, r.loan_id, r.reviewer_id, r.reviewee_id, r.rating, r.comment, r.created_at,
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

async function findReviewById(env, id) {
  return env.DB.prepare(`SELECT ${REVIEW_SELECT} ${REVIEW_FROM} WHERE r.id = ?`).bind(id).first();
}

function normalizePair(a, b) {
  return a < b ? [a, b] : [b, a];
}

async function hasActiveBorrowScope(env, { userId1, userId2, itemId = null, loanId = null, requestId = null }) {
  if (loanId) {
    const row = await env.DB.prepare(
      `SELECT 1 FROM loans
        WHERE id = ? AND status IN ('active', 'overdue') AND returned_at IS NULL
          AND ((borrower_id = ? AND owner_id = ?) OR (borrower_id = ? AND owner_id = ?))
        LIMIT 1`,
    )
      .bind(loanId, userId1, userId2, userId2, userId1)
      .first();
    return Boolean(row);
  }

  const activeLoan = await env.DB.prepare(
    `SELECT 1 FROM loans
      WHERE status IN ('active', 'overdue') AND returned_at IS NULL
        AND ((borrower_id = ? AND owner_id = ?) OR (borrower_id = ? AND owner_id = ?))
        ${itemId ? "AND item_id = ?" : ""}
      LIMIT 1`,
  )
    .bind(...(itemId ? [userId1, userId2, userId2, userId1, itemId] : [userId1, userId2, userId2, userId1]))
    .first();
  if (activeLoan) return true;

  const activeReq = await env.DB.prepare(
    `SELECT 1 FROM borrow_requests br
       JOIN items i ON i.id = br.item_id
      WHERE br.status IN ('pending', 'approved')
        AND ((br.requester_id = ? AND i.owner_id = ?) OR (br.requester_id = ? AND i.owner_id = ?))
        ${itemId ? "AND br.item_id = ?" : ""}
        ${requestId ? "AND br.id = ?" : ""}
      LIMIT 1`,
  )
    .bind(
      ...[
        userId1,
        userId2,
        userId2,
        userId1,
        ...(itemId ? [itemId] : []),
        ...(requestId ? [requestId] : []),
      ],
    )
    .first();
  return Boolean(activeReq);
}

async function canSendInConversation(env, conv, viewer) {
  if (!conv) return false;
  if (viewer?.role === "admin") return true;
  if (conv.type === "admin" && !conv.loan_id && !conv.item_id) return true;

  const roles = await env.DB.prepare(
    "SELECT id, role FROM users WHERE id IN (?, ?)",
  )
    .bind(conv.participant1_id, conv.participant2_id)
    .all();
  if ((roles.results || []).some((u) => u.role === "admin")) {
    return true;
  }

  if (conv.loan_id) {
    await markOverdueLoans(env);
    const loan = await findLoanById(env, conv.loan_id);
    return Boolean(loan && CHAT_STAGES.includes(loan.stage));
  }

  return hasActiveBorrowScope(env, {
    userId1: conv.participant1_id,
    userId2: conv.participant2_id,
    itemId: conv.item_id,
    requestId: conv.request_id,
  });
}

async function findConversationForViewer(env, convId, viewerId) {
  const row = await env.DB.prepare(
    `SELECT c.id, c.loan_id, c.item_id, c.request_id, c.type,
            c.participant1_id, c.participant2_id, c.created_at, c.updated_at,
            CASE WHEN c.participant1_id = ? THEN c.participant2_id ELSE c.participant1_id END AS participant_id,
            peer.full_name AS participant_name,
            peer.avatar AS participant_avatar,
            peer.role AS participant_role,
            viewer.role AS viewer_role,
            COALESCE(i.id, li.id) AS item_id,
            COALESCE(i.title, li.title) AS item_title,
            (SELECT m.text FROM messages m WHERE m.conversation_id = c.id ORDER BY m.created_at DESC, m.id DESC LIMIT 1) AS last_message,
            (SELECT m.created_at FROM messages m WHERE m.conversation_id = c.id ORDER BY m.created_at DESC, m.id DESC LIMIT 1) AS last_message_at,
            (SELECT COUNT(*) FROM messages m WHERE m.conversation_id = c.id AND m.sender_id <> ? AND m.is_read = 0) AS unread_count
       FROM conversations c
       JOIN users viewer ON viewer.id = ?
       JOIN users peer ON peer.id = CASE WHEN c.participant1_id = ? THEN c.participant2_id ELSE c.participant1_id END
       LEFT JOIN loans l ON l.id = c.loan_id
       LEFT JOIN items i ON i.id = c.item_id
       LEFT JOIN items li ON li.id = l.item_id
      WHERE c.id = ?`,
  )
    .bind(viewerId, viewerId, viewerId, viewerId, convId)
    .first();
  if (!row) return null;
  const canSend = await canSendInConversation(env, row, { role: row.viewer_role });
  const { viewer_role: _vr, participant1_id: _p1, participant2_id: _p2, ...cleanRow } = row;
  return normalizeConversation(cleanRow, canSend);
}

async function getOrCreateConversation(env, { loanId = null, itemId = null, requestId = null, userId1, userId2 }) {
  const [p1, p2] = normalizePair(userId1, userId2);
  let existing;
  if (loanId !== null) {
    existing = await env.DB.prepare(
      `SELECT id, loan_id, item_id, request_id, type, participant1_id, participant2_id, created_at, updated_at
         FROM conversations
        WHERE participant1_id = ? AND participant2_id = ? AND loan_id = ?
        ORDER BY id ASC LIMIT 1`,
    )
      .bind(p1, p2, loanId)
      .first();
  } else if (itemId !== null) {
    existing = await env.DB.prepare(
      `SELECT id, loan_id, item_id, request_id, type, participant1_id, participant2_id, created_at, updated_at
         FROM conversations
        WHERE participant1_id = ? AND participant2_id = ? AND loan_id IS NULL AND item_id = ?
        ORDER BY id ASC LIMIT 1`,
    )
      .bind(p1, p2, itemId)
      .first();
  } else {
    existing = await env.DB.prepare(
      `SELECT id, loan_id, item_id, request_id, type, participant1_id, participant2_id, created_at, updated_at
         FROM conversations
        WHERE participant1_id = ? AND participant2_id = ? AND loan_id IS NULL AND item_id IS NULL
        ORDER BY id ASC LIMIT 1`,
    )
      .bind(p1, p2)
      .first();
  }
  if (existing) {
    if (requestId !== null && existing.request_id !== requestId) {
      await env.DB.prepare("UPDATE conversations SET request_id = ? WHERE id = ?")
        .bind(requestId, existing.id)
        .run();
    }
    return existing;
  }

  const type = loanId ? "loan" : itemId ? "item" : "admin";
  return env.DB.prepare(
    `INSERT INTO conversations (loan_id, item_id, request_id, participant1_id, participant2_id, type)
     VALUES (?, ?, ?, ?, ?, ?)
     RETURNING id, loan_id, item_id, request_id, type, participant1_id, participant2_id, created_at, updated_at`,
  )
    .bind(loanId, itemId, requestId, p1, p2, type)
    .first();
}

// ---- main router ----

export default {
  async fetch(request, env) {
    const cors = buildCors(request);
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: cors });
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "") || "/";
    const method = request.method;

    try {
      // ---- Health & Uploaded Media ----
      if ((path === "/api/health" || path === "/health") && method === "GET") {
        return jsonResponse({ ok: true, status: "ok", timestamp: new Date().toISOString() }, 200, cors);
      }

      const mediaMatch = path.match(/^\/(?:api\/)?uploads\/(items_images|profile_pics|student_ids|loan_evidence)\/([^/]+)$/);
      if (mediaMatch && method === "GET") {
        const [, folder, fileId] = mediaMatch;
        const file = await env.DB.prepare(
          "SELECT mime_type, data FROM media_files WHERE folder = ? AND id = ?",
        )
          .bind(folder, fileId)
          .first();
        if (!file) throw new HttpError("Image not found", 404);
        const headers = new Headers(cors);
        headers.set("Content-Type", file.mime_type);
        headers.set("Cache-Control", "public, max-age=31536000, immutable");
        return new Response(base64ToBytes(file.data), { status: 200, headers });
      }

      // ---- Users / Auth ----
      if ((path === "/api/users/register" || path === "/api/auth/register") && method === "POST") {
        const body = await readBody(request);
        const fullName = String(body.full_name || "").trim();
        const email = String(body.email || "").trim().toLowerCase();
        const password = String(body.password || "");

        if (!fullName || fullName.length > 100) {
          throw new HttpError("Full name is required (max 100 characters)", 400);
        }
        if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
          throw new HttpError("Please provide a valid email", 400);
        }
        if (password.length < 8) {
          throw new HttpError("Password must be at least 8 characters", 400);
        }
        const existing = await env.DB.prepare("SELECT id FROM users WHERE LOWER(email) = ?").bind(email).first();
        if (existing) throw new HttpError("Email already registered", 409);

        const hash = await sha256Hex(password);
        const user = await env.DB.prepare(
          "INSERT INTO users (full_name, email, password, role) VALUES (?, ?, ?, 'user') RETURNING id, full_name, email, role, avatar, created_at, updated_at",
        )
          .bind(fullName, email, hash)
          .first();

        // Automatically open a direct support thread with an admin so admins
        // can message every registered user immediately.
        const admin = await env.DB.prepare("SELECT id FROM users WHERE role = 'admin' ORDER BY id LIMIT 1").first();
        if (admin && admin.id !== user.id) {
          await getOrCreateConversation(env, { userId1: user.id, userId2: admin.id });
        }

        const { accessToken, refreshToken } = await issueSession(env, user);
        return jsonResponse(
          { success: true, user, data: user, access_token: accessToken, refresh_token: refreshToken },
          201,
          cors,
          buildCookieHeaders(url, accessToken, refreshToken),
        );
      }

      if (path === "/api/users/login" && method === "POST") {
        const body = await readBody(request);
        const email = String(body.email || "").trim().toLowerCase();
        const password = String(body.password || "");
        if (!email || !password) {
          throw new HttpError("Email and password are required", 400);
        }
        const userRow = await env.DB.prepare("SELECT * FROM users WHERE LOWER(email) = ?").bind(email).first();
        if (!userRow || (await sha256Hex(password)) !== userRow.password) {
          throw new HttpError("Invalid email or password", 401);
        }
        const { password: _p, ...user } = userRow;
        const { accessToken, refreshToken } = await issueSession(env, user);
        return jsonResponse(
          { success: true, user, data: user, access_token: accessToken, refresh_token: refreshToken },
          200,
          cors,
          buildCookieHeaders(url, accessToken, refreshToken),
        );
      }

      if (path === "/api/users/refresh" && method === "POST") {
        const cookies = parseCookies(request);
        const body = await readBody(request);
        const rawRefresh = cookies.refreshToken || body.refresh_token || body.refreshToken;
        if (!rawRefresh) throw new HttpError("No refresh token", 401);

        const refreshSecret = env.JWT_REFRESH_SECRET || DEFAULT_REFRESH_SECRET;
        const verified = await verifyJwt(rawRefresh, refreshSecret);
        if (!verified.ok) {
          return jsonResponse(
            { success: false, message: "Invalid or expired refresh token" },
            401,
            cors,
            clearCookieHeaders(url),
          );
        }

        const tokenHash = await sha256Hex(rawRefresh);
        const row = await env.DB.prepare(
          "SELECT id, user_id, revoked, expires_at FROM refresh_tokens WHERE token = ?",
        )
          .bind(tokenHash)
          .first();

        if (!row || row.revoked || row.expires_at <= new Date().toISOString()) {
          await env.DB.prepare("UPDATE refresh_tokens SET revoked = 1 WHERE user_id = ?")
            .bind(verified.payload.id)
            .run();
          return jsonResponse(
            { success: false, message: "Session invalid, please log in again" },
            401,
            cors,
            clearCookieHeaders(url),
          );
        }

        await env.DB.prepare("UPDATE refresh_tokens SET revoked = 1 WHERE id = ?").bind(row.id).run();
        const user = await env.DB.prepare(
          "SELECT id, full_name, email, role, avatar, created_at, updated_at FROM users WHERE id = ?",
        )
          .bind(row.user_id)
          .first();
        if (!user) {
          return jsonResponse(
            { success: false, message: "User no longer exists" },
            401,
            cors,
            clearCookieHeaders(url),
          );
        }

        const { accessToken, refreshToken } = await issueSession(env, user);
        return jsonResponse(
          { success: true, user, data: user, access_token: accessToken, refresh_token: refreshToken },
          200,
          cors,
          buildCookieHeaders(url, accessToken, refreshToken),
        );
      }

      if (path === "/api/users/logout" && method === "POST") {
        const cookies = parseCookies(request);
        const body = await readBody(request);
        const rawRefresh = cookies.refreshToken || body.refresh_token || body.refreshToken;
        if (rawRefresh) {
          const tokenHash = await sha256Hex(rawRefresh);
          await env.DB.prepare("UPDATE refresh_tokens SET revoked = 1 WHERE token = ?").bind(tokenHash).run();
        }
        return jsonResponse({ success: true, ok: true, message: "Logged out" }, 200, cors, clearCookieHeaders(url));
      }

      if (path === "/api/users/logout-all" && method === "POST") {
        const user = await requireAuth(request, env);
        await env.DB.prepare("UPDATE refresh_tokens SET revoked = 1 WHERE user_id = ?").bind(user.id).run();
        return jsonResponse(
          { success: true, message: "Logged out from all devices" },
          200,
          cors,
          clearCookieHeaders(url),
        );
      }

      if (path === "/api/users/me" && method === "GET") {
        const user = await requireAuth(request, env);
        return jsonResponse({ success: true, user, data: user }, 200, cors);
      }

      if (path === "/api/users/me" && method === "PUT") {
        const user = await requireAuth(request, env);
        const body = await readBody(request);
        const fullName = body.full_name !== undefined ? String(body.full_name).trim() : user.full_name;
        if (!fullName || fullName.length > 100) throw new HttpError("Invalid full name", 400);
        const uploadedAvatar = await storeUploadedImage(env, body._files?.avatar, "profile_pics");
        const avatar =
          uploadedAvatar ?? (body.avatar !== undefined ? clean(body.avatar) || null : user.avatar);
        const updated = await env.DB.prepare(
          `UPDATE users SET full_name = ?, avatar = ?, updated_at = datetime('now')
            WHERE id = ?
            RETURNING id, full_name, email, role, avatar, student_id_url, student_id_status, overdue_strikes, is_banned, ban_reason, created_at, updated_at`,
        )
          .bind(fullName, avatar, user.id)
          .first();
        return jsonResponse({ success: true, user: updated }, 200, cors);
      }

      if (path === "/api/users/me/password" && method === "PUT") {
        const user = await requireAuth(request, env);
        const body = await readBody(request);
        const currentPassword = String(body.currentPassword || "");
        const newPassword = String(body.newPassword || "");
        if (newPassword.length < 8) throw new HttpError("New password must be at least 8 characters", 400);
        if (currentPassword === newPassword) {
          throw new HttpError("New password must be different from the current one", 400);
        }
        const row = await env.DB.prepare("SELECT password FROM users WHERE id = ?").bind(user.id).first();
        if (!row || (await sha256Hex(currentPassword)) !== row.password) {
          throw new HttpError("Current password is incorrect", 401);
        }
        const nextHash = await sha256Hex(newPassword);
        await env.DB.batch([
          env.DB.prepare("UPDATE users SET password = ?, updated_at = datetime('now') WHERE id = ?").bind(nextHash, user.id),
          env.DB.prepare("UPDATE refresh_tokens SET revoked = 1 WHERE user_id = ?").bind(user.id),
        ]);
        return jsonResponse(
          { success: true, message: "Password updated. Please log in again." },
          200,
          cors,
          clearCookieHeaders(url),
        );
      }

      if (path === "/api/users/me/student-id" && method === "POST") {
        const user = await requireAuth(request, env);
        const body = await readBody(request);
        const uploaded = await storeUploadedImage(env, body._files?.student_id || body._files?.image, "student_ids");
        const idUrl = uploaded || clean(body.student_id_url) || null;
        if (!idUrl) throw new HttpError("Student ID image is required", 400);
        const updated = await env.DB.prepare(
          `UPDATE users SET student_id_url = ?, student_id_status = 'pending', updated_at = datetime('now')
            WHERE id = ?
            RETURNING id, full_name, email, role, avatar, student_id_url, student_id_status, overdue_strikes, is_banned, ban_reason, created_at, updated_at`,
        )
          .bind(idUrl, user.id)
          .first();
        return jsonResponse({ success: true, user: updated }, 200, cors);
      }

      if (path === "/api/users/me/blocked" && method === "GET") {
        const user = await requireAuth(request, env);
        const { results } = await env.DB.prepare(
          `SELECT bu.blocked_id AS id, u.full_name, u.avatar, bu.created_at
             FROM blocked_users bu JOIN users u ON u.id = bu.blocked_id
            WHERE bu.blocker_id = ? ORDER BY bu.created_at DESC`,
        )
          .bind(user.id)
          .all();
        return jsonResponse({ success: true, blocked: results }, 200, cors);
      }

      {
        const umTrust = path.match(/^\/api\/users\/([^/]+)\/trust$/);
        if (umTrust && method === "GET") {
          await requireAuth(request, env);
          const targetId = parseId(umTrust[1], "user id");
          const trust = await computeTrustProfile(env, targetId);
          if (!trust) throw new HttpError("User not found", 404);
          return jsonResponse({ success: true, trust }, 200, cors);
        }

        const umReport = path.match(/^\/api\/users\/([^/]+)\/report$/);
        if (umReport && method === "POST") {
          const user = await requireAuth(request, env);
          const targetId = parseId(umReport[1], "user id");
          if (targetId === user.id) throw new HttpError("You cannot report yourself", 400);
          const target = await env.DB.prepare("SELECT id FROM users WHERE id = ?").bind(targetId).first();
          if (!target) throw new HttpError("User not found", 404);
          const body = await readBody(request);
          const reason = clean(body.reason) || "safety_concern";
          const details = clean(body.details) || null;
          if (reason.length > 80) throw new HttpError("Reason max 80 characters", 400);
          const report = await env.DB.prepare(
            "INSERT INTO user_reports (reporter_id, reported_user_id, reason, details) VALUES (?, ?, ?, ?) RETURNING *",
          )
            .bind(user.id, targetId, reason, details)
            .first();
          return jsonResponse({ success: true, report }, 201, cors);
        }

        const umBlock = path.match(/^\/api\/users\/([^/]+)\/block$/);
        if (umBlock && (method === "POST" || method === "DELETE")) {
          const user = await requireAuth(request, env);
          const targetId = parseId(umBlock[1], "user id");
          if (targetId === user.id) throw new HttpError("You cannot block yourself", 400);
          if (method === "POST") {
            await env.DB.prepare(
              "INSERT OR IGNORE INTO blocked_users (blocker_id, blocked_id) VALUES (?, ?)",
            )
              .bind(user.id, targetId)
              .run();
            return jsonResponse({ success: true, blocked: true }, 200, cors);
          } else {
            await env.DB.prepare("DELETE FROM blocked_users WHERE blocker_id = ? AND blocked_id = ?")
              .bind(user.id, targetId)
              .run();
            return jsonResponse({ success: true, blocked: false }, 200, cors);
          }
        }
      }

      // ---- Admin routes ----
      if (path.startsWith("/api/admin")) {
        const actor = await requireAuth(request, env);
        requireAdmin(actor);

        if (path === "/api/admin/dashboard/stats" && method === "GET") {
          const stats = await env.DB.prepare(
            `SELECT
              (SELECT COUNT(*) FROM users WHERE role = 'user') AS total_users,
              (SELECT COUNT(*) FROM users WHERE role = 'admin') AS total_admins,
              (SELECT COUNT(*) FROM items) AS total_items,
              (SELECT COUNT(*) FROM items WHERE is_available = 1) AS available_items,
              (SELECT COUNT(*) FROM borrow_requests) AS total_requests,
              (SELECT COUNT(*) FROM borrow_requests WHERE status = 'pending') AS pending_requests,
              (SELECT COUNT(*) FROM loans) AS total_loans,
              (SELECT COUNT(*) FROM loans WHERE status IN ('active', 'overdue')) AS active_loans,
              (SELECT COUNT(*) FROM loans WHERE returned_at IS NOT NULL) AS returned_loans,
              (SELECT COUNT(*) FROM reviews) AS total_reviews,
              (SELECT COUNT(*) FROM messages) AS total_messages,
              (SELECT COUNT(*) FROM conversations c
                 JOIN users p1 ON p1.id = c.participant1_id
                 JOIN users p2 ON p2.id = c.participant2_id
                WHERE p1.role = 'admin' OR p2.role = 'admin') AS support_chats,
              (SELECT COUNT(*) FROM messages m
                 JOIN conversations c ON c.id = m.conversation_id
                 JOIN users p1 ON p1.id = c.participant1_id
                 JOIN users p2 ON p2.id = c.participant2_id
                WHERE m.is_read = 0
                  AND (p1.role = 'admin' OR p2.role = 'admin')
                  AND m.sender_id = CASE WHEN p1.role = 'admin' THEN c.participant2_id ELSE c.participant1_id END) AS support_unread`,
          ).first();
          return jsonResponse({ success: true, stats }, 200, cors);
        }

        if (path === "/api/admin/users" && method === "GET") {
          const p = pageParams(url, 20);
          const role = oneOf(url.searchParams.get("role"), ROLES, "Role");
          const search = clean(url.searchParams.get("search"));
          const where = ["1 = 1"];
          const params = [];
          if (search) {
            where.push("(LOWER(u.full_name) LIKE LOWER(?) OR LOWER(u.email) LIKE LOWER(?))");
            params.push(`%${search}%`, `%${search}%`);
          }
          if (role) {
            where.push("u.role = ?");
            params.push(role);
          }
          const whereSql = where.join(" AND ");
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total FROM users u WHERE ${whereSql}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT u.id, u.full_name, u.email, u.role, u.avatar, u.created_at, u.updated_at,
                    (SELECT COUNT(*) FROM items i WHERE i.owner_id = u.id) AS items_count,
                    (SELECT COUNT(*) FROM borrow_requests br WHERE br.requester_id = u.id) AS requests_count,
                    (SELECT COUNT(*) FROM loans l WHERE l.borrower_id = u.id OR l.owner_id = u.id) AS loans_count
               FROM users u
              WHERE ${whereSql}
              ORDER BY u.created_at DESC, u.id DESC
              LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          return jsonResponse({ success: true, ...paginated("users", results, countRow.total, p) }, 200, cors);
        }

        let m = path.match(/^\/api\/admin\/users\/([^/]+)$/);
        if (m && method === "GET") {
          const userId = parseId(m[1], "user id");
          const user = await env.DB.prepare(
            `SELECT u.id, u.full_name, u.email, u.role, u.avatar, u.created_at, u.updated_at,
                    (SELECT COUNT(*) FROM items i WHERE i.owner_id = u.id) AS items_count,
                    (SELECT COUNT(*) FROM borrow_requests br WHERE br.requester_id = u.id) AS requests_count,
                    (SELECT COUNT(*) FROM loans l WHERE l.borrower_id = u.id OR l.owner_id = u.id) AS loans_count
               FROM users u WHERE u.id = ?`,
          )
            .bind(userId)
            .first();
          if (!user) throw new HttpError("User not found", 404);
          return jsonResponse({ success: true, user }, 200, cors);
        }

        if (m && method === "DELETE") {
          const userId = parseId(m[1], "user id");
          if (userId === actor.id) throw new HttpError("You cannot delete your own account", 400);
          const hasLoan = await env.DB.prepare(
            "SELECT 1 FROM loans WHERE borrower_id = ? OR owner_id = ? LIMIT 1",
          )
            .bind(userId, userId)
            .first();
          if (hasLoan) {
            throw new HttpError(
              "Cannot delete a user with loan history (loans and reviews would be lost)",
              409,
            );
          }
          const existing = await env.DB.prepare("SELECT id FROM users WHERE id = ?").bind(userId).first();
          if (!existing) throw new HttpError("User not found", 404);

          await env.DB.batch([
            env.DB.prepare(
              `DELETE FROM messages WHERE sender_id = ? OR conversation_id IN (
                 SELECT id FROM conversations WHERE participant1_id = ? OR participant2_id = ?
               )`,
            ).bind(userId, userId, userId),
            env.DB.prepare("DELETE FROM conversations WHERE participant1_id = ? OR participant2_id = ?").bind(
              userId,
              userId,
            ),
            env.DB.prepare(
              `DELETE FROM borrow_requests WHERE requester_id = ? OR item_id IN (
                 SELECT id FROM items WHERE owner_id = ?
               )`,
            ).bind(userId, userId),
            env.DB.prepare("DELETE FROM reviews WHERE reviewer_id = ? OR reviewee_id = ?").bind(userId, userId),
            env.DB.prepare("DELETE FROM items WHERE owner_id = ?").bind(userId),
            env.DB.prepare("DELETE FROM refresh_tokens WHERE user_id = ?").bind(userId),
            env.DB.prepare("DELETE FROM users WHERE id = ?").bind(userId),
          ]);
          return jsonResponse({ success: true, message: "User deleted" }, 200, cors);
        }

        m = path.match(/^\/api\/admin\/users\/([^/]+)\/role$/);
        if (m && method === "PATCH") {
          const userId = parseId(m[1], "user id");
          const body = await readBody(request);
          const role = String(body.role ?? "");
          if (!ROLES.includes(role)) {
            throw new HttpError(`Role must be one of: ${ROLES.join(", ")}`, 400);
          }
          if (userId === actor.id) throw new HttpError("You cannot change your own role", 400);
          const user = await env.DB.prepare(
            `UPDATE users SET role = ?, updated_at = datetime('now')
              WHERE id = ?
              RETURNING id, full_name, email, role, avatar, student_id_url, student_id_status, overdue_strikes, is_banned, ban_reason, created_at, updated_at`,
          )
            .bind(role, userId)
            .first();
          if (!user) throw new HttpError("User not found", 404);
          return jsonResponse({ success: true, user }, 200, cors);
        }

        m = path.match(/^\/api\/admin\/users\/([^/]+)\/student-id$/);
        if (m && method === "PATCH") {
          const userId = parseId(m[1], "user id");
          const body = await readBody(request);
          const status = oneOf(String(body.status || ""), STUDENT_ID_STATUSES, "Student ID status");
          if (!status) throw new HttpError("Status is required", 400);
          const user = await env.DB.prepare(
            `UPDATE users SET student_id_status = ?, updated_at = datetime('now')
              WHERE id = ?
              RETURNING id, full_name, email, role, avatar, student_id_url, student_id_status, overdue_strikes, is_banned, ban_reason, created_at, updated_at`,
          )
            .bind(status, userId)
            .first();
          if (!user) throw new HttpError("User not found", 404);
          return jsonResponse({ success: true, user }, 200, cors);
        }

        m = path.match(/^\/api\/admin\/users\/([^/]+)\/ban$/);
        if (m && method === "PATCH") {
          const userId = parseId(m[1], "user id");
          if (userId === actor.id) throw new HttpError("You cannot restrict your own account", 400);
          const body = await readBody(request);
          const isBanned = Boolean(body.is_banned);
          const banReason = isBanned ? clean(body.ban_reason) || "Policy violation" : null;
          const user = await env.DB.prepare(
            `UPDATE users SET is_banned = ?, ban_reason = ?, overdue_strikes = ?, updated_at = datetime('now')
              WHERE id = ?
              RETURNING id, full_name, email, role, avatar, student_id_url, student_id_status, overdue_strikes, is_banned, ban_reason, created_at, updated_at`,
          )
            .bind(isBanned ? 1 : 0, banReason, isBanned ? 3 : 0, userId)
            .first();
          if (!user) throw new HttpError("User not found", 404);
          return jsonResponse({ success: true, user }, 200, cors);
        }

        m = path.match(/^\/api\/admin\/items\/([^/]+)\/featured$/);
        if (m && method === "PATCH") {
          const itemId = parseId(m[1], "item id");
          const body = await readBody(request);
          const isFeatured = Boolean(body.is_featured);
          const sponsorLabel = isFeatured ? clean(body.sponsor_label) || "Featured" : null;
          await env.DB.prepare(
            "UPDATE items SET is_featured = ?, sponsor_label = ?, updated_at = datetime('now') WHERE id = ?",
          )
            .bind(isFeatured ? 1 : 0, sponsorLabel, itemId)
            .run();
          const item = await findItemById(env, itemId);
          if (!item) throw new HttpError("Item not found", 404);
          return jsonResponse({ success: true, item }, 200, cors);
        }

        if (path === "/api/admin/items" && method === "GET") {
          const p = pageParams(url, 20);
          const search = clean(url.searchParams.get("search"));
          const category = clean(url.searchParams.get("category"));
          const condition = clean(url.searchParams.get("condition"));
          const available = toBoolParam(url.searchParams.get("available"));
          const ownerIdRaw = url.searchParams.get("owner_id");
          const ownerId = ownerIdRaw ? parseId(ownerIdRaw, "owner id") : undefined;

          const where = ["1 = 1"];
          const params = [];
          if (search) {
            where.push("(LOWER(i.title) LIKE LOWER(?) OR LOWER(COALESCE(i.description, '')) LIKE LOWER(?))");
            params.push(`%${search}%`, `%${search}%`);
          }
          if (category) {
            where.push("LOWER(COALESCE(i.category, '')) = LOWER(?)");
            params.push(category);
          }
          if (condition) {
            where.push("LOWER(COALESCE(i.condition, '')) = LOWER(?)");
            params.push(condition);
          }
          if (available !== undefined) {
            where.push("i.is_available = ?");
            params.push(available ? 1 : 0);
          }
          if (ownerId !== undefined) {
            where.push("i.owner_id = ?");
            params.push(ownerId);
          }
          const whereSql = where.join(" AND ");
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total FROM items i WHERE ${whereSql}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT ${ITEM_SELECT} FROM items i JOIN users u ON u.id = i.owner_id
              WHERE ${whereSql}
              ORDER BY i.created_at DESC, i.id DESC
              LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          return jsonResponse(
            { success: true, ...paginated("items", results.map(normalizeItem), countRow.total, p) },
            200,
            cors,
          );
        }

        m = path.match(/^\/api\/admin\/items\/([^/]+)$/);
        if (m && method === "DELETE") {
          const itemId = parseId(m[1], "item id");
          const item = await env.DB.prepare("SELECT id FROM items WHERE id = ?").bind(itemId).first();
          if (!item) throw new HttpError("Item not found", 404);
          const hasLoan = await env.DB.prepare("SELECT 1 FROM loans WHERE item_id = ? LIMIT 1").bind(itemId).first();
          if (hasLoan) {
            throw new HttpError(
              "Cannot delete an item with loan history (loans and reviews would be lost)",
              409,
            );
          }
          await env.DB.batch([
            env.DB.prepare("UPDATE conversations SET item_id = NULL WHERE item_id = ?").bind(itemId),
            env.DB.prepare("DELETE FROM borrow_requests WHERE item_id = ?").bind(itemId),
            env.DB.prepare("DELETE FROM items WHERE id = ?").bind(itemId),
          ]);
          return jsonResponse({ success: true, message: "Item deleted" }, 200, cors);
        }

        if (path === "/api/admin/requests" && method === "GET") {
          const p = pageParams(url, 20);
          const status = oneOf(url.searchParams.get("status"), REQUEST_STATUSES, "Status");
          const search = clean(url.searchParams.get("search"));
          const where = ["1 = 1"];
          const params = [];
          if (status) {
            where.push("br.status = ?");
            params.push(status);
          }
          if (search) {
            where.push(
              "(LOWER(i.title) LIKE LOWER(?) OR LOWER(req.full_name) LIKE LOWER(?) OR LOWER(own.full_name) LIKE LOWER(?))",
            );
            params.push(`%${search}%`, `%${search}%`, `%${search}%`);
          }
          const whereSql = where.join(" AND ");
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total ${REQUEST_FROM} WHERE ${whereSql}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT ${REQUEST_SELECT} ${REQUEST_FROM}
              WHERE ${whereSql}
              ORDER BY br.created_at DESC, br.id DESC
              LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          return jsonResponse(
            { success: true, ...paginated("requests", results.map(normalizeRequest), countRow.total, p) },
            200,
            cors,
          );
        }

        m = path.match(/^\/api\/admin\/requests\/([^/]+)\/approve$/);
        if (m && method === "PATCH") {
          const requestId = parseId(m[1], "request id");
          const reqRow = await findRequestById(env, requestId);
          if (!reqRow) throw new HttpError("Request not found", 404);
          if (reqRow.status !== "pending") throw new HttpError(`This request is already ${reqRow.status}`, 409);
          const item = await env.DB.prepare("SELECT id, is_available FROM items WHERE id = ?")
            .bind(reqRow.item_id)
            .first();
          if (!item || !item.is_available) throw new HttpError("This item is no longer available", 409);
          const overlap = await env.DB.prepare(
            `SELECT 1 FROM borrow_requests
              WHERE item_id = ? AND status = 'approved' AND start_date <= ? AND end_date >= ? AND id <> ?
              LIMIT 1`,
          )
            .bind(reqRow.item_id, reqRow.end_date, reqRow.start_date, reqRow.id)
            .first();
          if (overlap) throw new HttpError("Another approved request already covers these dates", 409);

          const res = await env.DB.prepare(
            "UPDATE borrow_requests SET status = 'approved', updated_at = datetime('now') WHERE id = ? AND status = 'pending'",
          )
            .bind(reqRow.id)
            .run();
          if (!res.meta?.changes) throw new HttpError("This request was just changed, please refresh", 409);
          const updated = await findRequestById(env, reqRow.id);
          return jsonResponse({ success: true, request: updated }, 200, cors);
        }

        m = path.match(/^\/api\/admin\/requests\/([^/]+)\/reject$/);
        if (m && method === "PATCH") {
          const requestId = parseId(m[1], "request id");
          const reqRow = await findRequestById(env, requestId);
          if (!reqRow) throw new HttpError("Request not found", 404);
          if (reqRow.status !== "pending") throw new HttpError(`This request is already ${reqRow.status}`, 409);
          const res = await env.DB.prepare(
            "UPDATE borrow_requests SET status = 'rejected', updated_at = datetime('now') WHERE id = ? AND status = 'pending'",
          )
            .bind(reqRow.id)
            .run();
          if (!res.meta?.changes) throw new HttpError("This request was just changed, please refresh", 409);
          const updated = await findRequestById(env, reqRow.id);
          return jsonResponse({ success: true, request: updated }, 200, cors);
        }

        if (path === "/api/admin/loans" && method === "GET") {
          await markOverdueLoans(env);
          const p = pageParams(url, 20);
          const status = oneOf(url.searchParams.get("status"), LOAN_STATUSES, "Status");
          const stage = oneOf(url.searchParams.get("stage"), LOAN_STAGES, "Stage");
          const search = clean(url.searchParams.get("search"));
          const STAGE_WHERE = {
            awaiting_handover: "l.handed_over_at IS NULL AND l.returned_at IS NULL",
            on_loan: "l.handed_over_at IS NOT NULL AND l.returned_at IS NULL AND l.status <> 'overdue'",
            overdue: "l.status = 'overdue' AND l.returned_at IS NULL",
            returned: "l.returned_at IS NOT NULL",
          };
          const where = ["1 = 1"];
          const params = [];
          if (status) {
            where.push("l.status = ?");
            params.push(status);
          }
          if (stage) {
            where.push(`(${STAGE_WHERE[stage]})`);
          }
          if (search) {
            where.push(
              "(LOWER(i.title) LIKE LOWER(?) OR LOWER(b.full_name) LIKE LOWER(?) OR LOWER(o.full_name) LIKE LOWER(?))",
            );
            params.push(`%${search}%`, `%${search}%`, `%${search}%`);
          }
          const whereSql = where.join(" AND ");
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total ${LOAN_FROM} WHERE ${whereSql}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT ${LOAN_SELECT} ${LOAN_FROM}
              WHERE ${whereSql}
              ORDER BY l.created_at DESC, l.id DESC
              LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          return jsonResponse(
            { success: true, ...paginated("loans", results.map((r) => presentLoan(r, actor)), countRow.total, p) },
            200,
            cors,
          );
        }

        if (path === "/api/admin/reviews" && method === "GET") {
          const p = pageParams(url, 20);
          const ratingRaw = url.searchParams.get("rating");
          const rating = ratingRaw ? Number(ratingRaw) : undefined;
          if (rating !== undefined && (!Number.isInteger(rating) || rating < 1 || rating > 5)) {
            throw new HttpError("Rating must be a whole number from 1 to 5", 400);
          }
          const search = clean(url.searchParams.get("search"));
          const where = ["1 = 1"];
          const params = [];
          if (rating !== undefined) {
            where.push("r.rating = ?");
            params.push(rating);
          }
          if (search) {
            where.push(
              "(LOWER(rv.full_name) LIKE LOWER(?) OR LOWER(re.full_name) LIKE LOWER(?) OR LOWER(i.title) LIKE LOWER(?) OR LOWER(COALESCE(r.comment, '')) LIKE LOWER(?))",
            );
            params.push(`%${search}%`, `%${search}%`, `%${search}%`, `%${search}%`);
          }
          const whereSql = where.join(" AND ");
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total ${REVIEW_FROM} WHERE ${whereSql}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT ${REVIEW_SELECT} ${REVIEW_FROM}
              WHERE ${whereSql}
              ORDER BY r.created_at DESC, r.id DESC
              LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          return jsonResponse({ success: true, ...paginated("reviews", results, countRow.total, p) }, 200, cors);
        }

        m = path.match(/^\/api\/admin\/reviews\/([^/]+)$/);
        if (m && method === "GET") {
          const reviewId = parseId(m[1], "review id");
          const review = await findReviewById(env, reviewId);
          if (!review) throw new HttpError("Review not found", 404);
          return jsonResponse({ success: true, review }, 200, cors);
        }
        if (m && method === "DELETE") {
          const reviewId = parseId(m[1], "review id");
          const res = await env.DB.prepare("DELETE FROM reviews WHERE id = ?").bind(reviewId).run();
          if (!res.meta?.changes) throw new HttpError("Review not found", 404);
          return jsonResponse({ success: true, message: "Review deleted" }, 200, cors);
        }

        if (path === "/api/admin/support-chats" && method === "GET") {
          const p = pageParams(url, 20);
          // Ensure every registered regular user has an admin support thread so
          // newly created IDs are immediately reachable in Support Chats.
          await env.DB.prepare(
            `INSERT OR IGNORE INTO conversations (participant1_id, participant2_id, type)
             SELECT CASE WHEN ? < u.id THEN ? ELSE u.id END,
                    CASE WHEN ? < u.id THEN u.id ELSE ? END,
                    'admin'
               FROM users u
              WHERE u.role <> 'admin'`,
          )
            .bind(actor.id, actor.id, actor.id, actor.id)
            .run();

          const countRow = await env.DB.prepare(
            `SELECT COUNT(*) AS total
               FROM conversations c
               JOIN users p1 ON p1.id = c.participant1_id
               JOIN users p2 ON p2.id = c.participant2_id
              WHERE p1.role = 'admin' OR p2.role = 'admin'`,
          ).first();
          const { results } = await env.DB.prepare(
            `SELECT c.id, c.loan_id, c.item_id, c.request_id, c.type, c.created_at, c.updated_at,
                    nu.id AS participant_id,
                    nu.full_name AS participant_name,
                    nu.email AS participant_email,
                    nu.avatar AS participant_avatar,
                    nu.role AS participant_role,
                    (SELECT m.text FROM messages m WHERE m.conversation_id = c.id ORDER BY m.created_at DESC, m.id DESC LIMIT 1) AS last_message,
                    (SELECT m.created_at FROM messages m WHERE m.conversation_id = c.id ORDER BY m.created_at DESC, m.id DESC LIMIT 1) AS last_message_at,
                    (SELECT COUNT(*) FROM messages m WHERE m.conversation_id = c.id AND m.sender_id = nu.id AND m.is_read = 0) AS unread_count
               FROM conversations c
               JOIN users p1 ON p1.id = c.participant1_id
               JOIN users p2 ON p2.id = c.participant2_id
               JOIN users nu ON nu.id = CASE WHEN p1.role = 'admin' THEN c.participant2_id ELSE c.participant1_id END
              WHERE p1.role = 'admin' OR p2.role = 'admin'
              ORDER BY CASE WHEN last_message_at IS NULL THEN 1 ELSE 0 END ASC,
                       COALESCE(last_message_at, c.updated_at) DESC,
                       c.id DESC
              LIMIT ? OFFSET ?`,
          )
            .bind(p.limit, p.offset)
            .all();
          const formatted = results.map((r) => normalizeConversation(r, true));
          return jsonResponse(
            { success: true, ...paginated("conversations", formatted, countRow.total, p) },
            200,
            cors,
          );
        }

        if (path === "/api/admin/support-chats" && method === "POST") {
          const body = await readBody(request);
          const targetId = parseId(body.user_id ?? body.participant_id, "user id");
          if (targetId === actor.id) throw new HttpError("You cannot chat with yourself", 400);
          const target = await env.DB.prepare("SELECT id, role FROM users WHERE id = ?").bind(targetId).first();
          if (!target) throw new HttpError("User not found", 404);
          const conv = await getOrCreateConversation(env, { userId1: actor.id, userId2: target.id });
          const full = await findConversationForViewer(env, conv.id, actor.id);
          return jsonResponse({ success: true, conversation: full }, 201, cors);
        }

        m = path.match(/^\/api\/admin\/support-chats\/([^/]+)\/messages$/);
        if (m) {
          const convId = parseId(m[1], "conversation id");
          const isSupport = await env.DB.prepare(
            `SELECT 1 FROM conversations c
               JOIN users p1 ON p1.id = c.participant1_id
               JOIN users p2 ON p2.id = c.participant2_id
              WHERE c.id = ? AND (p1.role = 'admin' OR p2.role = 'admin')`,
          )
            .bind(convId)
            .first();
          if (!isSupport) throw new HttpError("Support chat not found", 404);

          if (method === "GET") {
            const p = pageParams(url, 50);
            const countRow = await env.DB.prepare(
              "SELECT COUNT(*) AS total FROM messages WHERE conversation_id = ?",
            )
              .bind(convId)
              .first();
            const { results } = await env.DB.prepare(
              `SELECT m.id, m.conversation_id, m.sender_id, m.text, m.is_read, m.created_at,
                      u.full_name AS sender_name, u.avatar AS sender_avatar
                 FROM messages m
                 JOIN users u ON u.id = m.sender_id
                WHERE m.conversation_id = ?
                ORDER BY m.created_at ASC, m.id ASC
                LIMIT ? OFFSET ?`,
            )
              .bind(convId, p.limit, p.offset)
              .all();
            await env.DB.prepare(
              "UPDATE messages SET is_read = 1 WHERE conversation_id = ? AND sender_id <> ? AND is_read = 0",
            )
              .bind(convId, actor.id)
              .run();
            return jsonResponse(
              { success: true, ...paginated("messages", results.map(normalizeMessage), countRow.total, p) },
              200,
              cors,
            );
          }

          if (method === "POST") {
            const body = await readBody(request);
            const text = String(body.text ?? "").trim();
            if (!text) throw new HttpError("Message cannot be empty", 400);
            if (text.length > MAX_MESSAGE_TEXT) {
              throw new HttpError(`Message cannot exceed ${MAX_MESSAGE_TEXT} characters`, 400);
            }
            const inserted = await env.DB.prepare(
              "INSERT INTO messages (conversation_id, sender_id, text) VALUES (?, ?, ?) RETURNING id",
            )
              .bind(convId, actor.id, text)
              .first();
            await env.DB.prepare("UPDATE conversations SET updated_at = datetime('now') WHERE id = ?")
              .bind(convId)
              .run();
            const message = await env.DB.prepare(
              `SELECT m.id, m.conversation_id, m.sender_id, m.text, m.is_read, m.created_at,
                      u.full_name AS sender_name, u.avatar AS sender_avatar
                 FROM messages m JOIN users u ON u.id = m.sender_id WHERE m.id = ?`,
            )
              .bind(inserted.id)
              .first();
            return jsonResponse({ success: true, message: normalizeMessage(message) }, 201, cors);
          }
        }

        if (path === "/api/admin/disputes" && method === "GET") {
          const p = pageParams(url, 20);
          const status = clean(url.searchParams.get("status"));
          const where = status ? "WHERE d.status = ?" : "";
          const params = status ? [status] : [];
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total FROM disputes d ${where}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT d.*, l.item_id, l.deposit_amount, l.handover_photo_url, l.return_photo_url,
                    i.title AS item_title, rep.full_name AS reporter_name
               FROM disputes d
               JOIN loans l ON l.id = d.loan_id
               JOIN items i ON i.id = l.item_id
               JOIN users rep ON rep.id = d.reporter_id
              ${where}
              ORDER BY d.created_at DESC LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          return jsonResponse({ success: true, ...paginated("disputes", results, countRow.total, p) }, 200, cors);
        }

        m = path.match(/^\/api\/admin\/disputes\/([^/]+)$/);
        if (m && method === "PATCH") {
          const disputeId = parseId(m[1], "dispute id");
          const existing = await env.DB.prepare("SELECT * FROM disputes WHERE id = ?").bind(disputeId).first();
          if (!existing) throw new HttpError("Dispute not found", 404);
          const body = await readBody(request);
          const resolution = oneOf(String(body.resolution || ""), DISPUTE_RESOLUTIONS, "Resolution");
          const adminNotes = clean(body.admin_notes) || null;
          if (!resolution) throw new HttpError("Resolution is required", 400);
          const stmts = [
            env.DB.prepare(
              `UPDATE disputes SET status = 'resolved', resolution = ?, admin_notes = ?, resolved_by = ?, updated_at = datetime('now')
                WHERE id = ?`,
            ).bind(resolution, adminNotes, actor.id, disputeId),
          ];
          if (resolution === "forfeit_deposit") {
            stmts.push(
              env.DB.prepare("UPDATE loans SET deposit_forfeited = 1, deposit_refunded = 0, updated_at = datetime('now') WHERE id = ?")
                .bind(existing.loan_id),
            );
          } else if (resolution === "refund_deposit") {
            const ref = `BCREF-DSP-${existing.loan_id}-${Date.now().toString(36).toUpperCase()}`;
            stmts.push(
              env.DB.prepare(
                "UPDATE loans SET deposit_forfeited = 0, deposit_refunded = 1, deposit_refunded_at = datetime('now'), refund_reference = ?, updated_at = datetime('now') WHERE id = ?",
              ).bind(ref, existing.loan_id),
            );
          }
          await env.DB.batch(stmts);
          const updated = await env.DB.prepare("SELECT * FROM disputes WHERE id = ?").bind(disputeId).first();
          return jsonResponse({ success: true, dispute: updated }, 200, cors);
        }

        if (path === "/api/admin/reports" && method === "GET") {
          const p = pageParams(url, 20);
          const countRow = await env.DB.prepare("SELECT COUNT(*) AS total FROM user_reports").first();
          const { results } = await env.DB.prepare(
            `SELECT ur.*, rep.full_name AS reporter_name, tgt.full_name AS reported_user_name
               FROM user_reports ur
               JOIN users rep ON rep.id = ur.reporter_id
               JOIN users tgt ON tgt.id = ur.reported_user_id
              ORDER BY ur.created_at DESC LIMIT ? OFFSET ?`,
          )
            .bind(p.limit, p.offset)
            .all();
          return jsonResponse({ success: true, ...paginated("reports", results, countRow.total, p) }, 200, cors);
        }
      }

      // ---- Items routes ----
      if (path.startsWith("/api/items")) {
        const user = await requireAuth(request, env);

        if ((path === "/api/items" || path === "/api/items/my") && method === "GET") {
          const p = pageParams(url, 10);
          const search = clean(url.searchParams.get("search"));
          const category = clean(url.searchParams.get("category"));
          const condition = clean(url.searchParams.get("condition"));
          const available = toBoolParam(url.searchParams.get("available"));
          const minPrice = url.searchParams.get("min_price") !== null && url.searchParams.get("min_price") !== "" ? Number(url.searchParams.get("min_price")) : undefined;
          const maxPrice = url.searchParams.get("max_price") !== null && url.searchParams.get("max_price") !== "" ? Number(url.searchParams.get("max_price")) : undefined;
          const pickupZone = clean(url.searchParams.get("pickup_zone"));
          const examEssential = toBoolParam(url.searchParams.get("exam_essential"));
          const featured = toBoolParam(url.searchParams.get("featured"));
          const availFrom = clean(url.searchParams.get("available_from"));
          const availTo = clean(url.searchParams.get("available_to"));
          const sort = oneOf(clean(url.searchParams.get("sort")), ITEM_SORTS, "Sort") || "newest";
          const ownerId =
            path === "/api/items/my"
              ? user.id
              : url.searchParams.get("owner_id")
                ? parseId(url.searchParams.get("owner_id"), "owner id")
                : undefined;

          const where = ["1 = 1"];
          const params = [];
          if (path === "/api/items") {
            where.push("i.owner_id NOT IN (SELECT blocked_id FROM blocked_users WHERE blocker_id = ?)");
            params.push(user.id);
          }
          if (search) {
            where.push("(LOWER(i.title) LIKE LOWER(?) OR LOWER(COALESCE(i.description, '')) LIKE LOWER(?))");
            params.push(`%${search}%`, `%${search}%`);
          }
          if (category) {
            where.push("LOWER(COALESCE(i.category, '')) = LOWER(?)");
            params.push(category);
          }
          if (condition) {
            where.push("LOWER(COALESCE(i.condition, '')) = LOWER(?)");
            params.push(condition);
          }
          if (available !== undefined) {
            where.push("i.is_available = ?");
            params.push(available ? 1 : 0);
          }
          if (minPrice !== undefined && !Number.isNaN(minPrice)) {
            where.push("COALESCE(i.per_day_charge, 0) >= ?");
            params.push(minPrice);
          }
          if (maxPrice !== undefined && !Number.isNaN(maxPrice)) {
            where.push("COALESCE(i.per_day_charge, 0) <= ?");
            params.push(maxPrice);
          }
          if (pickupZone) {
            where.push("LOWER(COALESCE(i.pickup_zone, '')) = LOWER(?)");
            params.push(pickupZone);
          }
          if (examEssential !== undefined) {
            where.push("COALESCE(i.is_exam_essential, 0) = ?");
            params.push(examEssential ? 1 : 0);
          }
          if (featured !== undefined) {
            where.push("COALESCE(i.is_featured, 0) = ?");
            params.push(featured ? 1 : 0);
          }
          if (availFrom && availTo && isValidDate(availFrom) && isValidDate(availTo)) {
            where.push(
              `NOT EXISTS (
                SELECT 1 FROM loans l WHERE l.item_id = i.id AND l.returned_at IS NULL
                  AND substr(l.start_date, 1, 10) <= ? AND substr(l.end_date, 1, 10) >= ?
              ) AND NOT EXISTS (
                SELECT 1 FROM borrow_requests br WHERE br.item_id = i.id AND br.status = 'approved'
                  AND substr(br.start_date, 1, 10) <= ? AND substr(br.end_date, 1, 10) >= ?
              )`,
            );
            params.push(availTo, availFrom, availTo, availFrom);
          }
          if (ownerId !== undefined) {
            where.push("i.owner_id = ?");
            params.push(ownerId);
          }
          const orderSql =
            sort === "most_borrowed"
              ? "borrow_count DESC, i.created_at DESC, i.id DESC"
              : sort === "price_asc"
                ? "COALESCE(i.per_day_charge, 0) ASC, i.created_at DESC"
                : sort === "price_desc"
                  ? "COALESCE(i.per_day_charge, 0) DESC, i.created_at DESC"
                  : "COALESCE(i.is_featured, 0) DESC, i.created_at DESC, i.id DESC";
          const whereSql = where.join(" AND ");
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total FROM items i WHERE ${whereSql}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT ${ITEM_SELECT} FROM items i JOIN users u ON u.id = i.owner_id
              WHERE ${whereSql}
              ORDER BY ${orderSql}
              LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          return jsonResponse(
            { success: true, ...paginated("items", results.map(normalizeItem), countRow.total, p) },
            200,
            cors,
          );
        }

        if (path === "/api/items" && method === "POST") {
          requireNotBanned(user);
          const body = await readBody(request);
          const title = clean(body.title);
          if (!title || title.length > 150) throw new HttpError("Title is required (max 150 characters)", 400);
          const description = clean(body.description) || null;
          const category = clean(body.category) || null;
          if (category && category.length > 50) throw new HttpError("Category max 50 characters", 400);
          const condition = clean(body.condition) || "good";
          if (!CONDITIONS.includes(condition.toLowerCase())) {
            throw new HttpError(`Condition must be one of: ${CONDITIONS.join(", ")}`, 400);
          }
          const isGroupItem = toBoolParam(body.is_group_item) ?? false;
          const groupName = isGroupItem ? clean(body.group_name) || null : null;
          if (isGroupItem && !groupName) throw new HttpError("Group name is required for group items", 400);
          const itemValue = Math.max(0, round2(Number(body.item_value) || 0));
          const depositAmount = Math.max(0, round2(Number(body.deposit_amount) || 0));
          const perDayCharge = Math.max(0, round2(Number(body.per_day_charge) || 0));
          const insuranceAmount = Math.max(0, round2(Number(body.insurance_amount) || 0));
          const insuranceType = String(body.insurance_type || "per_loan").trim().toLowerCase();
          if (!INSURANCE_TYPES.includes(insuranceType)) {
            throw new HttpError(`Insurance type must be one of: ${INSURANCE_TYPES.join(", ")}`, 400);
          }
          const minBorrowerRating = Math.min(5, Math.max(0, round2(Number(body.min_borrower_rating) || 0)));
          const pickupZone = clean(body.pickup_zone) || null;
          const isExamEssential = toBoolParam(body.is_exam_essential) ?? false;
          const isFeatured = user.role === "admin" ? (toBoolParam(body.is_featured) ?? false) : false;
          const sponsorLabel = isFeatured ? clean(body.sponsor_label) || "Featured" : null;
          const uploadedImage = await storeUploadedImage(env, body._files?.image, "items_images");
          const imageUrl = uploadedImage ?? (clean(body.image_url) || null);

          const inserted = await env.DB.prepare(
            `INSERT INTO items
               (title, description, image_url, category, condition, owner_id, is_group_item, group_name,
                item_value, deposit_amount, per_day_charge, insurance_amount, insurance_type,
                min_borrower_rating, pickup_zone, is_exam_essential, is_featured, sponsor_label)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
             RETURNING id`,
          )
            .bind(
              title,
              description,
              imageUrl,
              category,
              condition.toLowerCase(),
              user.id,
              isGroupItem ? 1 : 0,
              groupName,
              itemValue,
              depositAmount,
              perDayCharge,
              insuranceAmount,
              insuranceType,
              minBorrowerRating,
              pickupZone,
              isExamEssential ? 1 : 0,
              isFeatured ? 1 : 0,
              sponsorLabel,
            )
            .first();
          const item = await findItemById(env, inserted.id);
          return jsonResponse({ success: true, item }, 201, cors);
        }

        const m = path.match(/^\/api\/items\/([^/]+)$/);
        if (m) {
          const itemId = parseId(m[1], "item id");
          const existing = await findItemById(env, itemId);
          if (!existing) throw new HttpError("Item not found", 404);

          if (method === "GET") {
            return jsonResponse({ success: true, item: existing }, 200, cors);
          }

          if (existing.owner_id !== user.id && user.role !== "admin") {
            throw new HttpError("You can only modify your own items", 403);
          }

          if (method === "PUT") {
            const body = await readBody(request);
            const activeLoan = await env.DB.prepare(
              "SELECT 1 FROM loans WHERE item_id = ? AND status IN ('active', 'overdue') LIMIT 1",
            )
              .bind(itemId)
              .first();
            if (toBoolParam(body.is_available) === true && activeLoan) {
              throw new HttpError(
                "This item is on loan; it becomes available when the return is confirmed",
                409,
              );
            }
            const title = body.title !== undefined ? clean(body.title) : existing.title;
            if (!title || title.length > 150) throw new HttpError("Title is required (max 150 characters)", 400);
            const description = body.description !== undefined ? clean(body.description) || null : existing.description;
            const category = body.category !== undefined ? clean(body.category) || null : existing.category;
            const condition =
              body.condition !== undefined ? String(body.condition).trim().toLowerCase() : existing.condition;
            const isGroupItem =
              body.is_group_item !== undefined ? toBoolParam(body.is_group_item) : existing.is_group_item;
            const groupName = isGroupItem
              ? body.group_name !== undefined
                ? clean(body.group_name) || null
                : existing.group_name
              : null;
            if (isGroupItem && !groupName) throw new HttpError("Group name is required for group items", 400);
            const isAvailable =
              body.is_available !== undefined ? toBoolParam(body.is_available) : existing.is_available;
            const itemValue =
              body.item_value !== undefined ? Math.max(0, round2(Number(body.item_value) || 0)) : existing.item_value;
            const depositAmount =
              body.deposit_amount !== undefined
                ? Math.max(0, round2(Number(body.deposit_amount) || 0))
                : existing.deposit_amount;
            const perDayCharge =
              body.per_day_charge !== undefined
                ? Math.max(0, round2(Number(body.per_day_charge) || 0))
                : existing.per_day_charge;
            const insuranceAmount =
              body.insurance_amount !== undefined
                ? Math.max(0, round2(Number(body.insurance_amount) || 0))
                : existing.insurance_amount;
            const insuranceType =
              body.insurance_type !== undefined
                ? String(body.insurance_type).trim().toLowerCase()
                : existing.insurance_type;
            if (!INSURANCE_TYPES.includes(insuranceType)) {
              throw new HttpError(`Insurance type must be one of: ${INSURANCE_TYPES.join(", ")}`, 400);
            }
            const uploadedImage = await storeUploadedImage(env, body._files?.image, "items_images");
            const imageUrl =
              uploadedImage ?? (body.image_url !== undefined ? clean(body.image_url) || null : existing.image_url);
            const minBorrowerRating =
              body.min_borrower_rating !== undefined
                ? Math.min(5, Math.max(0, round2(Number(body.min_borrower_rating) || 0)))
                : existing.min_borrower_rating;
            const pickupZone = body.pickup_zone !== undefined ? clean(body.pickup_zone) || null : existing.pickup_zone;
            const isExamEssential =
              body.is_exam_essential !== undefined ? toBoolParam(body.is_exam_essential) : existing.is_exam_essential;

            await env.DB.prepare(
              `UPDATE items SET title = ?, description = ?, image_url = ?, category = ?, condition = ?,
                                is_group_item = ?, group_name = ?, is_available = ?,
                                item_value = ?, deposit_amount = ?, per_day_charge = ?,
                                insurance_amount = ?, insurance_type = ?,
                                min_borrower_rating = ?, pickup_zone = ?, is_exam_essential = ?,
                                updated_at = datetime('now')
                WHERE id = ?`,
            )
              .bind(
                title,
                description,
                imageUrl,
                category,
                condition,
                isGroupItem ? 1 : 0,
                groupName,
                isAvailable ? 1 : 0,
                itemValue,
                depositAmount,
                perDayCharge,
                insuranceAmount,
                insuranceType,
                minBorrowerRating,
                pickupZone,
                isExamEssential ? 1 : 0,
                itemId,
              )
              .run();
            const item = await findItemById(env, itemId);
            return jsonResponse({ success: true, item }, 200, cors);
          }

          if (method === "DELETE") {
            const activeLoan = await env.DB.prepare(
              "SELECT 1 FROM loans WHERE item_id = ? AND status IN ('active', 'overdue') LIMIT 1",
            )
              .bind(itemId)
              .first();
            if (activeLoan) throw new HttpError("Cannot delete an item that is currently on loan", 409);
            await env.DB.batch([
              env.DB.prepare("UPDATE conversations SET item_id = NULL WHERE item_id = ?").bind(itemId),
              env.DB.prepare("DELETE FROM borrow_requests WHERE item_id = ?").bind(itemId),
              env.DB.prepare("DELETE FROM items WHERE id = ?").bind(itemId),
            ]);
            return jsonResponse({ success: true, message: "Item deleted" }, 200, cors);
          }
        }
      }

      // ---- Borrow Requests routes ----
      if (path.startsWith("/api/requests")) {
        const user = await requireAuth(request, env);

        if (path === "/api/requests" && method === "POST") {
          requireNotBanned(user);
          const body = await readBody(request);
          const itemId = parseId(body.item_id, "item id");
          const start = String(body.start_date || "").trim();
          const end = String(body.end_date || "").trim();
          const message = body.message ? String(body.message).trim() : null;

          if (!isValidDate(start) || !isValidDate(end)) {
            throw new HttpError("Date must be valid and in YYYY-MM-DD format", 400);
          }
          if (start < todayString()) throw new HttpError("Start Date cannot be in Past", 400);
          if (end < start) throw new HttpError("End date cannot be before start date", 400);
          if (daysBetween(start, end) + 1 > MAX_DAYS) {
            throw new HttpError(`You can borrow an item for at most ${MAX_DAYS} days`, 400);
          }
          if (message && message.length > 500) {
            throw new HttpError("Message can be at most 500 characters", 400);
          }

          const item = await env.DB.prepare("SELECT * FROM items WHERE id = ?").bind(itemId).first();
          if (!item) throw new HttpError("Item not found", 404);
          if (item.owner_id === user.id) throw new HttpError("You cannot request your own item", 400);
          if (!item.is_available) throw new HttpError("This item is not available right now", 409);

          const isBlocked = await env.DB.prepare(
            "SELECT 1 FROM blocked_users WHERE (blocker_id = ? AND blocked_id = ?) OR (blocker_id = ? AND blocked_id = ?) LIMIT 1",
          )
            .bind(user.id, item.owner_id, item.owner_id, user.id)
            .first();
          if (isBlocked) throw new HttpError("You cannot request items from this user", 403);

          const minRating = Number(item.min_borrower_rating ?? 0);
          if (minRating > 0) {
            const sum = await env.DB.prepare(
              "SELECT COUNT(*) AS total, COALESCE(AVG(rating), 0) AS avg FROM reviews WHERE reviewee_id = ?",
            )
              .bind(user.id)
              .first();
            const revCount = Number(sum?.total ?? 0);
            const avg = Number(sum?.avg ?? 0);
            if (revCount === 0 || avg < minRating) {
              throw new HttpError(
                `This item requires a minimum borrower rating of ${minRating.toFixed(1)} stars (your rating: ${revCount === 0 ? "none yet" : avg.toFixed(1)})`,
                403,
              );
            }
          }

          const dup = await env.DB.prepare(
            "SELECT 1 FROM borrow_requests WHERE item_id = ? AND requester_id = ? AND status = 'pending' LIMIT 1",
          )
            .bind(itemId, user.id)
            .first();
          if (dup) throw new HttpError("You already have a pending request for this item", 409);

          const overlap = await env.DB.prepare(
            `SELECT 1 FROM borrow_requests
              WHERE item_id = ? AND status = 'approved' AND start_date <= ? AND end_date >= ? LIMIT 1`,
          )
            .bind(itemId, end, start)
            .first();
          if (overlap) throw new HttpError("The item is already booked for those dates", 409);

          const inserted = await env.DB.prepare(
            `INSERT INTO borrow_requests (item_id, requester_id, start_date, end_date, message)
             VALUES (?, ?, ?, ?, ?) RETURNING id`,
          )
            .bind(itemId, user.id, start, end, message)
            .first();
          const created = await findRequestById(env, inserted.id);
          return jsonResponse(
            { success: true, request: created, charges: calculateLoanCharges(item, start, end) },
            201,
            cors,
          );
        }

        if ((path === "/api/requests/my" || path === "/api/requests/incoming") && method === "GET") {
          const p = pageParams(url, 10);
          const status = oneOf(url.searchParams.get("status")?.toLowerCase(), REQUEST_STATUSES, "Status");
          const where = [path === "/api/requests/my" ? "br.requester_id = ?" : "i.owner_id = ?"];
          const params = [user.id];
          if (status) {
            where.push("br.status = ?");
            params.push(status);
          }
          const whereSql = where.join(" AND ");
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total ${REQUEST_FROM} WHERE ${whereSql}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT ${REQUEST_SELECT} ${REQUEST_FROM}
              WHERE ${whereSql}
              ORDER BY br.created_at DESC, br.id DESC
              LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          return jsonResponse(
            { success: true, ...paginated("requests", results.map(normalizeRequest), countRow.total, p) },
            200,
            cors,
          );
        }

        let m = path.match(/^\/api\/requests\/([^/]+)\/charges$/);
        if (m && method === "GET") {
          const requestId = parseId(m[1], "request id");
          const reqRow = await findRequestById(env, requestId);
          if (!reqRow) throw new HttpError("Request not found", 404);
          const involved = reqRow.requester_id === user.id || reqRow.owner_id === user.id;
          if (!involved && user.role !== "admin") {
            throw new HttpError("You are not allowed to view this request", 403);
          }
          const charges = calculateLoanCharges(reqRow, reqRow.start_date, reqRow.end_date);
          return jsonResponse(
            {
              success: true,
              charges: {
                request_id: reqRow.id,
                item_id: reqRow.item_id,
                ...charges,
                ...presentCharges({
                  ...charges,
                  deposit_paid: false,
                  insurance_paid: false,
                  rental_paid: false,
                  deposit_refunded: false,
                }),
              },
            },
            200,
            cors,
          );
        }

        m = path.match(/^\/api\/requests\/([^/]+)\/(approve|reject|cancel)$/);
        if (m && method === "PATCH") {
          const requestId = parseId(m[1], "request id");
          const action = m[2];
          const reqRow = await findRequestById(env, requestId);
          if (!reqRow) throw new HttpError("Request not found", 404);

          if (action === "cancel") {
            if (reqRow.requester_id !== user.id) {
              throw new HttpError("Only the requester can cancel this request", 403);
            }
          } else {
            if (reqRow.owner_id !== user.id) {
              throw new HttpError(`Only the item owner can ${action} this request`, 403);
            }
          }
          if (reqRow.status !== "pending") {
            throw new HttpError(`This request is already ${reqRow.status}`, 409);
          }

          if (action === "approve") {
            const item = await env.DB.prepare("SELECT id, is_available FROM items WHERE id = ?")
              .bind(reqRow.item_id)
              .first();
            if (!item || !item.is_available) throw new HttpError("This item is no longer available", 409);
            const overlap = await env.DB.prepare(
              `SELECT 1 FROM borrow_requests
                WHERE item_id = ? AND status = 'approved' AND start_date <= ? AND end_date >= ? AND id <> ? LIMIT 1`,
            )
              .bind(reqRow.item_id, reqRow.end_date, reqRow.start_date, reqRow.id)
              .first();
            if (overlap) throw new HttpError("Another approved request already covers these dates", 409);
          }

          const toStatus = action === "approve" ? "approved" : action === "reject" ? "rejected" : "cancelled";
          const res = await env.DB.prepare(
            "UPDATE borrow_requests SET status = ?, updated_at = datetime('now') WHERE id = ? AND status = 'pending'",
          )
            .bind(toStatus, reqRow.id)
            .run();
          if (!res.meta?.changes) throw new HttpError("This request was just changed, please refresh", 409);
          const updated = await findRequestById(env, reqRow.id);
          if (action === "approve") {
            updated.charges = calculateLoanCharges(updated, updated.start_date, updated.end_date);
          }
          return jsonResponse({ success: true, request: updated }, 200, cors);
        }

        m = path.match(/^\/api\/requests\/([^/]+)$/);
        if (m && method === "GET") {
          const requestId = parseId(m[1], "request id");
          const reqRow = await findRequestById(env, requestId);
          if (!reqRow) throw new HttpError("Request not found", 404);
          const involved = reqRow.requester_id === user.id || reqRow.owner_id === user.id;
          if (!involved && user.role !== "admin") {
            throw new HttpError("You are not allowed to view this request", 403);
          }
          return jsonResponse({ success: true, request: reqRow }, 200, cors);
        }
      }

      // ---- Loans routes ----
      if (path.startsWith("/api/loans")) {
        const user = await requireAuth(request, env);

        if (path === "/api/loans" && method === "POST") {
          const body = await readBody(request);
          const requestId = parseId(body.request_id, "request id");
          const reqRow = await findRequestById(env, requestId);
          if (!reqRow) throw new HttpError("Request not found", 404);
          if (reqRow.owner_id !== user.id) throw new HttpError("Only the item owner can start a loan", 403);
          if (reqRow.status !== "approved") {
            throw new HttpError(`Only approved requests can become loans (this one is ${reqRow.status})`, 409);
          }
          const dup = await env.DB.prepare("SELECT id FROM loans WHERE request_id = ?").bind(requestId).first();
          if (dup) throw new HttpError("A loan already exists for this request", 409);

          const charges = calculateLoanCharges(reqRow, reqRow.start_date, reqRow.end_date);
          const inserted = await env.DB.prepare(
            `INSERT INTO loans (request_id, item_id, borrower_id, owner_id, start_date, end_date, handover_code,
                                deposit_amount, insurance_amount, per_day_charge, rental_days, rental_total)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
             RETURNING id`,
          )
            .bind(
              reqRow.id,
              reqRow.item_id,
              reqRow.requester_id,
              reqRow.owner_id,
              reqRow.start_date,
              reqRow.end_date,
              generateHandoverCode(),
              charges.deposit_amount,
              charges.insurance_amount,
              charges.per_day_charge,
              charges.rental_days,
              charges.rental_total,
            )
            .first();
          const loan = await findLoanById(env, inserted.id);
          const presented = presentLoan(loan, user);
          presented.charges = presentCharges(loan);
          return jsonResponse({ success: true, loan: presented }, 201, cors);
        }

        if ((path === "/api/loans/borrowing" || path === "/api/loans/lending") && method === "GET") {
          await markOverdueLoans(env);
          const p = pageParams(url, 10);
          const status = oneOf(url.searchParams.get("status")?.toLowerCase(), LOAN_STATUSES, "Status");
          const where = [path === "/api/loans/borrowing" ? "l.borrower_id = ?" : "l.owner_id = ?"];
          const params = [user.id];
          if (status) {
            where.push("l.status = ?");
            params.push(status);
          }
          const whereSql = where.join(" AND ");
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total ${LOAN_FROM} WHERE ${whereSql}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT ${LOAN_SELECT} ${LOAN_FROM}
              WHERE ${whereSql}
              ORDER BY l.created_at DESC, l.id DESC
              LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          if (path === "/api/loans/lending") {
            await Promise.all(results.map((r) => ensureLoanHandoverCode(env, r)));
          }
          return jsonResponse(
            { success: true, ...paginated("loans", results.map((r) => presentLoan(r, user)), countRow.total, p) },
            200,
            cors,
          );
        }

        let m = path.match(/^\/api\/loans\/([^/]+)\/charges$/);
        if (m && method === "GET") {
          await markOverdueLoans(env);
          const loan = await findLoanById(env, parseId(m[1], "loan id"));
          if (!loan) throw new HttpError("Loan not found", 404);
          if (loan.borrower_id !== user.id && loan.owner_id !== user.id && user.role !== "admin") {
            throw new HttpError("You are not allowed to view this loan", 403);
          }
          return jsonResponse(
            { success: true, charges: { loan_id: loan.id, stage: loan.stage, ...presentCharges(loan) } },
            200,
            cors,
          );
        }

        m = path.match(/^\/api\/loans\/([^/]+)\/(deposit|insurance|rental|refund-deposit)$/);
        if (m && method === "POST") {
          await markOverdueLoans(env);
          const loan = await findLoanById(env, parseId(m[1], "loan id"));
          if (!loan) throw new HttpError("Loan not found", 404);
          const kind = m[2];
          const body = await readBody(request);

          if (kind === "refund-deposit") {
            if (loan.owner_id !== user.id && user.role !== "admin") {
              throw new HttpError("Only the item owner can refund the deposit", 403);
            }
            if (!loan.deposit_paid) throw new HttpError("No deposit was paid for this loan", 409);
            if (loan.deposit_refunded) throw new HttpError("The deposit for this loan was already refunded", 409);
            if (user.role !== "admin" && loan.stage !== "returned") {
              throw new HttpError("Confirm the return before refunding the deposit", 409);
            }
            const ref = body.payment_reference
              ? String(body.payment_reference).trim().slice(0, 120)
              : `BCREF-${Date.now().toString(36).toUpperCase()}-${randomHex4()}`;
            const res = await env.DB.prepare(
              `UPDATE loans SET deposit_refunded = 1, deposit_refunded_at = datetime('now'),
                                refund_reference = ?, updated_at = datetime('now')
                WHERE id = ? AND deposit_paid = 1 AND deposit_refunded = 0`,
            )
              .bind(ref, loan.id)
              .run();
            if (!res.meta?.changes) throw new HttpError("The deposit was just refunded, please refresh", 409);
            const updated = await findLoanById(env, loan.id);
            return jsonResponse(
              {
                success: true,
                loan: {
                  ...presentLoan(updated, user),
                  charges: presentCharges(updated),
                  payment: { kind: "refund", amount: Number(loan.deposit_amount), reference: ref },
                },
              },
              201,
              cors,
            );
          }

          if (loan.borrower_id !== user.id) {
            throw new HttpError(`Only the borrower can pay the ${kind}`, 403);
          }
          const payMethod = String(body.method || "").trim().toLowerCase();
          if (!PAYMENT_METHODS.includes(payMethod)) {
            throw new HttpError(`Payment method must be one of: ${PAYMENT_METHODS.join(", ")}`, 400);
          }
          const ref = body.payment_reference
            ? String(body.payment_reference).trim().slice(0, 120)
            : `BCPAY-${Date.now().toString(36).toUpperCase()}-${randomHex4()}`;

          if (kind === "deposit") {
            if (loan.deposit_paid) throw new HttpError("The deposit for this loan is already paid", 409);
            const res = await env.DB.prepare(
              `UPDATE loans SET deposit_paid = 1, deposit_paid_at = datetime('now'),
                                deposit_method = ?, deposit_reference = ?, updated_at = datetime('now')
                WHERE id = ? AND deposit_paid = 0`,
            )
              .bind(payMethod, ref, loan.id)
              .run();
            if (!res.meta?.changes) throw new HttpError("The deposit was just paid, please refresh", 409);
          } else if (kind === "insurance") {
            if (loan.insurance_paid) throw new HttpError("The insurance for this loan is already paid", 409);
            if (!loan.deposit_paid) {
              throw new HttpError("Pay the deposit first so the insurance sits on top of it", 409);
            }
            const res = await env.DB.prepare(
              `UPDATE loans SET insurance_paid = 1, insurance_paid_at = datetime('now'),
                                insurance_method = ?, insurance_reference = ?, updated_at = datetime('now')
                WHERE id = ? AND insurance_paid = 0`,
            )
              .bind(payMethod, ref, loan.id)
              .run();
            if (!res.meta?.changes) throw new HttpError("The insurance was just paid, please refresh", 409);
          } else if (kind === "rental") {
            if (loan.rental_paid) throw new HttpError("The rental charge for this loan is already paid", 409);
            if (Number(loan.rental_total) <= 0) throw new HttpError("This loan has no rental charge to pay", 409);
            if (!loan.deposit_paid) {
              throw new HttpError("Pay the deposit first so the rental sits on top of it", 409);
            }
            const res = await env.DB.prepare(
              `UPDATE loans SET rental_paid = 1, rental_paid_at = datetime('now'),
                                rental_method = ?, rental_reference = ?, updated_at = datetime('now')
                WHERE id = ? AND rental_paid = 0 AND rental_total > 0`,
            )
              .bind(payMethod, ref, loan.id)
              .run();
            if (!res.meta?.changes) throw new HttpError("The rental was just paid, please refresh", 409);
          }

          const updated = await findLoanById(env, loan.id);
          const amount =
            kind === "deposit"
              ? Number(loan.deposit_amount)
              : kind === "insurance"
                ? Number(loan.insurance_amount)
                : Number(loan.rental_total);
          return jsonResponse(
            {
              success: true,
              loan: {
                ...presentLoan(updated, user),
                charges: presentCharges(updated),
                payment: { kind, amount, method: payMethod, reference: ref },
              },
            },
            201,
            cors,
          );
        }

        m = path.match(/^\/api\/loans\/([^/]+)\/handover$/);
        if (m && method === "PATCH") {
          await markOverdueLoans(env);
          const loan = await findLoanById(env, parseId(m[1], "loan id"));
          if (!loan) throw new HttpError("Loan not found", 404);
          if (loan.borrower_id !== user.id) throw new HttpError("Only the borrower can confirm the handover", 403);
          if (loan.stage !== "awaiting_handover") {
            throw new HttpError(`This loan is already ${loan.stage.replace("_", " ")}`, 409);
          }
          const body = await readBody(request);
          const code = String(body.code || "").trim();
          if (!code || code !== loan.handover_code) throw new HttpError("Incorrect handover code", 400);
          const busy = await env.DB.prepare(
            "SELECT 1 FROM loans WHERE item_id = ? AND handed_over_at IS NOT NULL AND returned_at IS NULL LIMIT 1",
          )
            .bind(loan.item_id)
            .first();
          if (busy) throw new HttpError("This item is still out on another loan", 409);
          const handoverPhoto = await storeUploadedImage(env, body._files?.photo || body._files?.image, "loan_evidence");
          const photoUrl = handoverPhoto ?? clean(body.handover_photo_url) ?? loan.handover_photo_url ?? null;

          const res = await env.DB.prepare(
            "UPDATE loans SET handed_over_at = datetime('now'), handover_photo_url = ?, updated_at = datetime('now') WHERE id = ? AND status = 'active' AND handed_over_at IS NULL",
          )
            .bind(photoUrl, loan.id)
            .run();
          if (!res.meta?.changes) throw new HttpError("This loan was just changed, please refresh", 409);
          await env.DB.prepare("UPDATE items SET is_available = 0, updated_at = datetime('now') WHERE id = ?")
            .bind(loan.item_id)
            .run();
          const updated = await findLoanById(env, loan.id);
          return jsonResponse(
            { success: true, loan: { ...presentLoan(updated, user), charges: presentCharges(updated) } },
            200,
            cors,
          );
        }

        m = path.match(/^\/api\/loans\/([^/]+)\/handover-photo$/);
        if (m && method === "POST") {
          const loan = await findLoanById(env, parseId(m[1], "loan id"));
          if (!loan) throw new HttpError("Loan not found", 404);
          if (loan.borrower_id !== user.id && loan.owner_id !== user.id) {
            throw new HttpError("Not allowed on this loan", 403);
          }
          const body = await readBody(request);
          const photoUrl = await storeUploadedImage(env, body._files?.photo || body._files?.image, "loan_evidence");
          if (!photoUrl) throw new HttpError("Photo file is required", 400);
          await env.DB.prepare("UPDATE loans SET handover_photo_url = ?, updated_at = datetime('now') WHERE id = ?")
            .bind(photoUrl, loan.id)
            .run();
          const updated = await findLoanById(env, loan.id);
          return jsonResponse({ success: true, loan: presentLoan(updated, user), photo_url: photoUrl }, 200, cors);
        }

        m = path.match(/^\/api\/loans\/([^/]+)\/return-photo$/);
        if (m && method === "POST") {
          const loan = await findLoanById(env, parseId(m[1], "loan id"));
          if (!loan) throw new HttpError("Loan not found", 404);
          if (loan.borrower_id !== user.id && loan.owner_id !== user.id) {
            throw new HttpError("Not allowed on this loan", 403);
          }
          const body = await readBody(request);
          const photoUrl = await storeUploadedImage(env, body._files?.photo || body._files?.image, "loan_evidence");
          if (!photoUrl) throw new HttpError("Photo file is required", 400);
          await env.DB.prepare("UPDATE loans SET return_photo_url = ?, updated_at = datetime('now') WHERE id = ?")
            .bind(photoUrl, loan.id)
            .run();
          const updated = await findLoanById(env, loan.id);
          return jsonResponse({ success: true, loan: presentLoan(updated, user), photo_url: photoUrl }, 200, cors);
        }

        m = path.match(/^\/api\/loans\/([^/]+)\/return$/);
        if (m && method === "PATCH") {
          await markOverdueLoans(env);
          const loan = await findLoanById(env, parseId(m[1], "loan id"));
          if (!loan) throw new HttpError("Loan not found", 404);
          if (loan.owner_id !== user.id) throw new HttpError("Only the item owner can confirm the return", 403);
          if (loan.stage !== "on_loan" && loan.stage !== "overdue") {
            throw new HttpError(
              loan.stage === "returned" ? "This loan is already returned" : "This item hasn't been handed over yet",
              409,
            );
          }
          const body = await readBody(request);
          const uploadedReturnPhoto = await storeUploadedImage(env, body._files?.photo || body._files?.image, "loan_evidence");
          const returnPhotoUrl = uploadedReturnPhoto ?? clean(body.return_photo_url) ?? loan.return_photo_url ?? null;
          const lateDays = Number(loan.late_days ?? 0);
          const lateFee = Number(loan.late_fee ?? 0);
          const forfeited = Boolean(loan.deposit_forfeited) || (loan.deposit_amount > 0 && lateFee >= loan.deposit_amount);

          const refundRef = `BCREF-RET-${loan.id}-${Date.now().toString(36).toUpperCase()}`;
          const res = await env.DB.prepare(
            "UPDATE loans SET status = 'returned', returned_at = datetime('now'), return_photo_url = ?, deposit_forfeited = ?, updated_at = datetime('now') WHERE id = ? AND handed_over_at IS NOT NULL AND returned_at IS NULL",
          )
            .bind(returnPhotoUrl, forfeited ? 1 : 0, loan.id)
            .run();
          if (!res.meta?.changes) throw new HttpError("This loan was just changed, please refresh", 409);

          const stmts = [
            env.DB.prepare("UPDATE items SET is_available = 1, updated_at = datetime('now') WHERE id = ?").bind(
              loan.item_id,
            ),
          ];
          if (lateDays > 0) {
            stmts.push(
              env.DB.prepare(
                `UPDATE users
                    SET overdue_strikes = COALESCE(overdue_strikes, 0) + 1,
                        is_banned = CASE WHEN COALESCE(overdue_strikes, 0) + 1 >= 3 THEN 1 ELSE COALESCE(is_banned, 0) END,
                        ban_reason = CASE WHEN COALESCE(overdue_strikes, 0) + 1 >= 3 THEN '3 late return strikes' ELSE ban_reason END,
                        updated_at = datetime('now')
                  WHERE id = ?`,
              ).bind(loan.borrower_id),
            );
          }
          if (loan.deposit_paid && !loan.deposit_refunded && !forfeited) {
            stmts.push(
              env.DB.prepare(
                "UPDATE loans SET deposit_refunded = 1, deposit_refunded_at = datetime('now'), refund_reference = ?, updated_at = datetime('now') WHERE id = ?",
              ).bind(refundRef, loan.id),
            );
          }
          await env.DB.batch(stmts);
          const updated = await findLoanById(env, loan.id);
          return jsonResponse(
            { success: true, loan: { ...presentLoan(updated, user), charges: presentCharges(updated) } },
            200,
            cors,
          );
        }

        m = path.match(/^\/api\/loans\/([^/]+)\/disputes?$/);
        if (m && method === "GET") {
          const loanId = parseId(m[1], "loan id");
          const loan = await findLoanById(env, loanId);
          if (!loan) throw new HttpError("Loan not found", 404);
          if (loan.borrower_id !== user.id && loan.owner_id !== user.id && user.role !== "admin") {
            throw new HttpError("You are not allowed to view disputes for this loan", 403);
          }
          const { results } = await env.DB.prepare(
            `SELECT d.*, u.full_name AS reporter_name
               FROM disputes d JOIN users u ON u.id = d.reporter_id
              WHERE d.loan_id = ? ORDER BY d.created_at DESC`,
          )
            .bind(loanId)
            .all();
          return jsonResponse({ success: true, disputes: results }, 200, cors);
        }

        if (m && method === "POST") {
          const loanId = parseId(m[1], "loan id");
          const loan = await findLoanById(env, loanId);
          if (!loan) throw new HttpError("Loan not found", 404);
          if (loan.borrower_id !== user.id && loan.owner_id !== user.id) {
            throw new HttpError("Only loan participants can file a dispute", 403);
          }
          const body = await readBody(request);
          const reason = oneOf(String(body.reason || "item_damaged").toLowerCase(), DISPUTE_REASONS, "Reason");
          const description = clean(body.description) || null;
          const uploadedPhoto = await storeUploadedImage(env, body._files?.photo || body._files?.image, "loan_evidence");
          const evidenceUrl = uploadedPhoto ?? clean(body.evidence_photo_url) ?? null;
          const dispute = await env.DB.prepare(
            `INSERT INTO disputes (loan_id, reporter_id, reason, description, evidence_photo_url)
             VALUES (?, ?, ?, ?, ?) RETURNING *`,
          )
            .bind(loanId, user.id, reason, description, evidenceUrl)
            .first();
          return jsonResponse({ success: true, dispute }, 201, cors);
        }

        m = path.match(/^\/api\/loans\/([^/]+)$/);
        if (m && method === "GET") {
          await markOverdueLoans(env);
          const loan = await findLoanById(env, parseId(m[1], "loan id"));
          if (!loan) throw new HttpError("Loan not found", 404);
          if (loan.borrower_id !== user.id && loan.owner_id !== user.id && user.role !== "admin") {
            throw new HttpError("You are not allowed to view this loan", 403);
          }
          return jsonResponse({ success: true, loan: presentLoan(loan, user) }, 200, cors);
        }
      }

      // ---- Wanted Board routes ----
      if (path.startsWith("/api/wanted")) {
        const user = await requireAuth(request, env);

        if (path === "/api/wanted" && method === "GET") {
          const p = pageParams(url, 20);
          const category = clean(url.searchParams.get("category"));
          const where = ["w.status = 'open'"];
          const params = [];
          if (category) {
            where.push("LOWER(COALESCE(w.category, '')) = LOWER(?)");
            params.push(category);
          }
          const whereSql = where.join(" AND ");
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total FROM wanted_requests w WHERE ${whereSql}`)
            .bind(...params)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT w.*, u.full_name AS requester_name, u.avatar AS requester_avatar,
                    COALESCE(u.student_id_status, 'unverified') AS requester_student_id_status
               FROM wanted_requests w JOIN users u ON u.id = w.requester_id
              WHERE ${whereSql}
              ORDER BY w.created_at DESC LIMIT ? OFFSET ?`,
          )
            .bind(...params, p.limit, p.offset)
            .all();
          return jsonResponse(
            {
              success: true,
              ...paginated(
                "wanted",
                results.map((r) => ({ ...r, created_at: toUtcIso(r.created_at) })),
                countRow.total,
                p,
              ),
            },
            200,
            cors,
          );
        }

        if (path === "/api/wanted" && method === "POST") {
          requireNotBanned(user);
          const body = await readBody(request);
          const title = clean(body.title);
          if (!title || title.length > 160) throw new HttpError("Title is required (max 160 characters)", 400);
          const category = clean(body.category) || null;
          const notes = clean(body.notes) || null;
          const neededFrom = clean(body.needed_from) || null;
          const neededTo = clean(body.needed_to) || null;
          const row = await env.DB.prepare(
            `INSERT INTO wanted_requests (requester_id, title, category, notes, needed_from, needed_to)
             VALUES (?, ?, ?, ?, ?, ?) RETURNING *`,
          )
            .bind(user.id, title, category, notes, neededFrom, neededTo)
            .first();
          return jsonResponse(
            {
              success: true,
              wanted: {
                ...row,
                requester_name: user.full_name,
                requester_avatar: user.avatar,
                requester_student_id_status: user.student_id_status || "unverified",
                created_at: toUtcIso(row.created_at),
              },
            },
            201,
            cors,
          );
        }

        const wm = path.match(/^\/api\/wanted\/([^/]+)$/);
        if (wm && (method === "PATCH" || method === "DELETE")) {
          const wantedId = parseId(wm[1], "wanted id");
          const existing = await env.DB.prepare("SELECT * FROM wanted_requests WHERE id = ?").bind(wantedId).first();
          if (!existing) throw new HttpError("Wanted request not found", 404);
          if (existing.requester_id !== user.id && user.role !== "admin") {
            throw new HttpError("Not allowed", 403);
          }
          if (method === "DELETE") {
            await env.DB.prepare("DELETE FROM wanted_requests WHERE id = ?").bind(wantedId).run();
            return jsonResponse({ success: true, message: "Deleted" }, 200, cors);
          }
          const body = await readBody(request);
          const nextStatus = oneOf(String(body.status || "fulfilled"), ["open", "fulfilled", "closed"], "Status");
          const updated = await env.DB.prepare("UPDATE wanted_requests SET status = ? WHERE id = ? RETURNING *")
            .bind(nextStatus, wantedId)
            .first();
          return jsonResponse({ success: true, wanted: updated }, 200, cors);
        }
      }

      // ---- Reviews routes ----
      if (path.startsWith("/api/reviews")) {
        const user = await requireAuth(request, env);

        if (path === "/api/reviews" && method === "POST") {
          const body = await readBody(request);
          const loanId = parseId(body.loan_id, "loan id");
          const rating = Number(body.rating);
          if (body.rating === undefined || !Number.isInteger(rating) || rating < 1 || rating > 5) {
            throw new HttpError("Rating must be a whole number from 1 to 5", 400);
          }
          const comment = body.comment ? String(body.comment).trim() : null;
          if (comment && comment.length > 500) throw new HttpError("Comment can be at most 500 characters", 400);

          const loan = await env.DB.prepare("SELECT id, borrower_id, owner_id, returned_at FROM loans WHERE id = ?")
            .bind(loanId)
            .first();
          if (!loan) throw new HttpError("Loan not found", 404);
          const isBorrower = loan.borrower_id === user.id;
          const isOwner = loan.owner_id === user.id;
          if (!isBorrower && !isOwner) throw new HttpError("You can only review loans you were part of", 403);
          if (!loan.returned_at) throw new HttpError("You can review only after the item is returned", 409);

          const revieweeId = isBorrower ? loan.owner_id : loan.borrower_id;
          const dup = await env.DB.prepare("SELECT 1 FROM reviews WHERE loan_id = ? AND reviewer_id = ?")
            .bind(loanId, user.id)
            .first();
          if (dup) throw new HttpError("You already reviewed this loan", 409);

          const inserted = await env.DB.prepare(
            "INSERT INTO reviews (loan_id, reviewer_id, reviewee_id, rating, comment) VALUES (?, ?, ?, ?, ?) RETURNING id",
          )
            .bind(loanId, user.id, revieweeId, rating, comment)
            .first();
          const review = await findReviewById(env, inserted.id);
          return jsonResponse({ success: true, review }, 201, cors);
        }

        if ((path === "/api/reviews/received" || path === "/api/reviews/given") && method === "GET") {
          const p = pageParams(url, 10);
          const isReceived = path === "/api/reviews/received";
          const col = isReceived ? "r.reviewee_id" : "r.reviewer_id";
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total ${REVIEW_FROM} WHERE ${col} = ?`)
            .bind(user.id)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT ${REVIEW_SELECT} ${REVIEW_FROM} WHERE ${col} = ? ORDER BY r.created_at DESC LIMIT ? OFFSET ?`,
          )
            .bind(user.id, p.limit, p.offset)
            .all();
          const payload = { success: true, ...paginated("reviews", results, countRow.total, p) };
          if (isReceived) {
            const sum = await env.DB.prepare(
              "SELECT COUNT(*) AS total, COALESCE(ROUND(AVG(rating), 2), 0) AS average FROM reviews WHERE reviewee_id = ?",
            )
              .bind(user.id)
              .first();
            payload.summary = sum;
          }
          return jsonResponse(payload, 200, cors);
        }

        let m = path.match(/^\/api\/reviews\/user\/([^/]+)$/);
        if (m && method === "GET") {
          const targetId = parseId(m[1], "user id");
          const target = await env.DB.prepare("SELECT id, full_name, avatar FROM users WHERE id = ?")
            .bind(targetId)
            .first();
          if (!target) throw new HttpError("User not found", 404);
          const p = pageParams(url, 10);
          const countRow = await env.DB.prepare(`SELECT COUNT(*) AS total ${REVIEW_FROM} WHERE r.reviewee_id = ?`)
            .bind(targetId)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT ${REVIEW_SELECT} ${REVIEW_FROM} WHERE r.reviewee_id = ? ORDER BY r.created_at DESC LIMIT ? OFFSET ?`,
          )
            .bind(targetId, p.limit, p.offset)
            .all();
          const sum = await env.DB.prepare(
            "SELECT COUNT(*) AS total, COALESCE(ROUND(AVG(rating), 2), 0) AS average FROM reviews WHERE reviewee_id = ?",
          )
            .bind(targetId)
            .first();
          return jsonResponse(
            { success: true, user: target, summary: sum, ...paginated("reviews", results, countRow.total, p) },
            200,
            cors,
          );
        }

        m = path.match(/^\/api\/reviews\/loan\/([^/]+)$/);
        if (m && method === "GET") {
          const loanId = parseId(m[1], "loan id");
          const loan = await env.DB.prepare("SELECT id, borrower_id, owner_id FROM loans WHERE id = ?")
            .bind(loanId)
            .first();
          if (!loan) throw new HttpError("Loan not found", 404);
          if (loan.borrower_id !== user.id && loan.owner_id !== user.id && user.role !== "admin") {
            throw new HttpError("You are not allowed to view these reviews", 403);
          }
          const { results } = await env.DB.prepare(
            `SELECT ${REVIEW_SELECT} ${REVIEW_FROM} WHERE r.loan_id = ? ORDER BY r.created_at`,
          )
            .bind(loanId)
            .all();
          return jsonResponse({ success: true, reviews: results }, 200, cors);
        }

        m = path.match(/^\/api\/reviews\/([^/]+)$/);
        if (m && method === "GET") {
          const reviewId = parseId(m[1], "review id");
          const review = await findReviewById(env, reviewId);
          if (!review) throw new HttpError("Review not found", 404);
          return jsonResponse({ success: true, review }, 200, cors);
        }
      }

      // ---- Chats routes ----
      if (path.startsWith("/api/chats")) {
        const user = await requireAuth(request, env);

        if ((path === "/api/chats/my" || path === "/api/chats") && method === "GET") {
          const p = pageParams(url, 20);
          const countRow = await env.DB.prepare(
            "SELECT COUNT(*) AS total FROM conversations WHERE participant1_id = ? OR participant2_id = ?",
          )
            .bind(user.id, user.id)
            .first();
          const { results } = await env.DB.prepare(
            `SELECT c.id, c.loan_id, c.item_id, c.request_id, c.type,
                    c.participant1_id, c.participant2_id, c.created_at, c.updated_at,
                    CASE WHEN c.participant1_id = ? THEN c.participant2_id ELSE c.participant1_id END AS participant_id,
                    peer.full_name AS participant_name,
                    peer.avatar AS participant_avatar,
                    peer.role AS participant_role,
                    COALESCE(i.id, li.id) AS item_id,
                    COALESCE(i.title, li.title) AS item_title,
                    (SELECT m.text FROM messages m WHERE m.conversation_id = c.id ORDER BY m.created_at DESC, m.id DESC LIMIT 1) AS last_message,
                    (SELECT m.created_at FROM messages m WHERE m.conversation_id = c.id ORDER BY m.created_at DESC, m.id DESC LIMIT 1) AS last_message_at,
                    (SELECT COUNT(*) FROM messages m WHERE m.conversation_id = c.id AND m.sender_id <> ? AND m.is_read = 0) AS unread_count
               FROM conversations c
               JOIN users peer ON peer.id = CASE WHEN c.participant1_id = ? THEN c.participant2_id ELSE c.participant1_id END
               LEFT JOIN loans l ON l.id = c.loan_id
               LEFT JOIN items i ON i.id = c.item_id
               LEFT JOIN items li ON li.id = l.item_id
              WHERE c.participant1_id = ? OR c.participant2_id = ?
              ORDER BY COALESCE(last_message_at, c.updated_at) DESC, c.id DESC
              LIMIT ? OFFSET ?`,
          )
            .bind(user.id, user.id, user.id, user.id, user.id, p.limit, p.offset)
            .all();
          const conversations = await Promise.all(
            results.map(async (r) => {
              const canSend = await canSendInConversation(env, r, user);
              const { participant1_id: _p1, participant2_id: _p2, ...cleanRow } = r;
              return normalizeConversation(cleanRow, canSend);
            }),
          );
          return jsonResponse(
            { success: true, ...paginated("conversations", conversations, countRow.total, p) },
            200,
            cors,
          );
        }

        if (path === "/api/chats/admin" && method === "POST") {
          const admin = await env.DB.prepare("SELECT id FROM users WHERE role = 'admin' ORDER BY id LIMIT 1").first();
          if (!admin) throw new HttpError("No admin is available right now", 503);
          if (admin.id === user.id) throw new HttpError("You cannot start a conversation with yourself", 400);
          const conv = await getOrCreateConversation(env, { userId1: user.id, userId2: admin.id });
          const full = await findConversationForViewer(env, conv.id, user.id);
          return jsonResponse({ success: true, conversation: full }, 201, cors);
        }

        let m = path.match(/^\/api\/chats\/loan\/([^/]+)$/);
        if (m && method === "POST") {
          await markOverdueLoans(env);
          const loanId = parseId(m[1], "loan id");
          const loan = await findLoanById(env, loanId);
          if (!loan) throw new HttpError("Loan not found", 404);
          const isBorrower = loan.borrower_id === user.id;
          const isOwner = loan.owner_id === user.id;
          if (!isBorrower && !isOwner && user.role !== "admin") {
            throw new HttpError("You are not part of this loan", 403);
          }
          if (!CHAT_STAGES.includes(loan.stage)) {
            throw new HttpError(`Chat is not available while this loan is ${loan.stage.replace("_", " ")}`, 403);
          }
          const otherUserId = isBorrower ? loan.owner_id : loan.borrower_id;
          const conv = await getOrCreateConversation(env, { loanId, userId1: user.id, userId2: otherUserId });
          const full = await findConversationForViewer(env, conv.id, user.id);
          return jsonResponse({ success: true, conversation: full }, 201, cors);
        }

        if (path === "/api/chats" && method === "POST") {
          const body = await readBody(request);
          const participantId = parseId(body.participant_id, "participant id");
          if (participantId === user.id) throw new HttpError("You cannot start a conversation with yourself", 400);
          const participant = await env.DB.prepare("SELECT id, role FROM users WHERE id = ?")
            .bind(participantId)
            .first();
          if (!participant) throw new HttpError("Participant not found", 404);

          const isBlocked = await env.DB.prepare(
            "SELECT 1 FROM blocked_users WHERE (blocker_id = ? AND blocked_id = ?) OR (blocker_id = ? AND blocked_id = ?) LIMIT 1",
          )
            .bind(user.id, participantId, participantId, user.id)
            .first();
          if (isBlocked) throw new HttpError("Cannot chat with a blocked user", 403);

          const loanId =
            body.loan_id !== undefined && body.loan_id !== null ? parseId(body.loan_id, "loan id") : null;
          const itemId =
            body.item_id !== undefined && body.item_id !== null ? parseId(body.item_id, "item id") : null;
          const requestId =
            body.request_id !== undefined && body.request_id !== null ? parseId(body.request_id, "request id") : null;
          const involvesAdmin = user.role === "admin" || participant.role === "admin";

          let conv;
          if (loanId) {
            await markOverdueLoans(env);
            const loan = await findLoanById(env, loanId);
            if (!loan) throw new HttpError("Loan not found", 404);
            const parties = [loan.borrower_id, loan.owner_id].filter((id, i, arr) => arr.indexOf(id) === i);
            const userIsParty = parties.includes(user.id);
            if (!userIsParty && user.role !== "admin") throw new HttpError("You are not part of this loan", 403);
            if (!parties.includes(participantId)) {
              throw new HttpError("You can only chat with the borrower or owner of this loan", 400);
            }
            if (!involvesAdmin && !CHAT_STAGES.includes(loan.stage)) {
              throw new HttpError(`Chat is not available while this loan is ${loan.stage.replace("_", " ")}`, 403);
            }
            const otherUserId = userIsParty ? parties.find((id) => id !== user.id) : participantId;
            conv = await getOrCreateConversation(env, { loanId, userId1: user.id, userId2: otherUserId });
          } else if (itemId || requestId) {
            let resolvedItemId = itemId;
            if (!resolvedItemId && requestId) {
              const reqRow = await env.DB.prepare("SELECT item_id FROM borrow_requests WHERE id = ?").bind(requestId).first();
              if (!reqRow) throw new HttpError("Request not found", 404);
              resolvedItemId = reqRow.item_id;
            }
            const item = await env.DB.prepare("SELECT id, owner_id FROM items WHERE id = ?").bind(resolvedItemId).first();
            if (!item) throw new HttpError("Item not found", 404);
            if (item.owner_id !== user.id && item.owner_id !== participantId && user.role !== "admin") {
              throw new HttpError("You can only chat about an item during a borrow request or loan", 403);
            }
            if (!involvesAdmin) {
              const allowed = await hasActiveBorrowScope(env, {
                userId1: user.id,
                userId2: participantId,
                itemId: resolvedItemId,
                requestId,
              });
              if (!allowed) {
                throw new HttpError(
                  "Users can only chat during an active borrow request or loan",
                  403,
                );
              }
            }
            conv = await getOrCreateConversation(env, {
              itemId: resolvedItemId,
              requestId,
              userId1: user.id,
              userId2: participantId,
            });
          } else {
            if (!involvesAdmin) {
              throw new HttpError("Direct chat is only available between a user and an admin", 403);
            }
            conv = await getOrCreateConversation(env, { userId1: user.id, userId2: participantId });
          }
          const full = await findConversationForViewer(env, conv.id, user.id);
          return jsonResponse({ success: true, conversation: full }, 201, cors);
        }

        m = path.match(/^\/api\/chats\/([^/]+)\/stream$/);
        if (m && method === "GET") {
          const convId = parseId(m[1], "conversation id");
          const conv = await env.DB.prepare("SELECT * FROM conversations WHERE id = ?").bind(convId).first();
          if (!conv) throw new HttpError("Conversation not found", 404);
          const isMember = conv.participant1_id === user.id || conv.participant2_id === user.id;
          if (!isMember && user.role !== "admin") throw new HttpError("Conversation not found", 404);

          let lastId = Number(url.searchParams.get("after_id") || 0);
          const sseHeaders = new Headers(cors);
          sseHeaders.set("Content-Type", "text/event-stream; charset=utf-8");
          sseHeaders.set("Cache-Control", "no-cache");
          const sseEnc = new TextEncoder();
          const stream = new ReadableStream({
            async start(controller) {
              try {
                controller.enqueue(sseEnc.encode("retry: 2000\n\n"));
                for (let tick = 0; tick < 12; tick++) {
                  const { results } = await env.DB.prepare(
                    `SELECT m.id, m.conversation_id, m.sender_id, m.text, m.is_read, m.created_at,
                            u.full_name AS sender_name, u.avatar AS sender_avatar
                       FROM messages m JOIN users u ON u.id = m.sender_id
                      WHERE m.conversation_id = ? AND m.id > ?
                      ORDER BY m.id ASC LIMIT 50`,
                  )
                    .bind(convId, lastId)
                    .all();
                  if (results.length > 0) {
                    const normalized = results.map(normalizeMessage);
                    lastId = normalized[normalized.length - 1].id;
                    controller.enqueue(sseEnc.encode(`event: messages\ndata: ${JSON.stringify(normalized)}\n\n`));
                  } else {
                    controller.enqueue(sseEnc.encode(": keep-alive\n\n"));
                  }
                  if (tick < 11) {
                    await new Promise((r) => setTimeout(r, 1500));
                  }
                }
              } catch {
                // client disconnected or Worker terminated cleanly
              } finally {
                try { controller.close(); } catch {}
              }
            },
          });
          return new Response(stream, { status: 200, headers: sseHeaders });
        }

        m = path.match(/^\/api\/chats\/([^/]+)\/messages$/);
        if (m) {
          const convId = parseId(m[1], "conversation id");
          const conv = await env.DB.prepare("SELECT * FROM conversations WHERE id = ?").bind(convId).first();
          if (!conv) throw new HttpError("Conversation not found", 404);
          const isMember = conv.participant1_id === user.id || conv.participant2_id === user.id;
          if (!isMember && user.role !== "admin") throw new HttpError("Conversation not found", 404);

          if (method === "GET") {
            const p = pageParams(url, 20);
            const countRow = await env.DB.prepare(
              "SELECT COUNT(*) AS total FROM messages WHERE conversation_id = ?",
            )
              .bind(convId)
              .first();
            const { results } = await env.DB.prepare(
              `SELECT m.id, m.conversation_id, m.sender_id, m.text, m.is_read, m.created_at,
                      u.full_name AS sender_name, u.avatar AS sender_avatar
                 FROM messages m JOIN users u ON u.id = m.sender_id
                WHERE m.conversation_id = ?
                ORDER BY m.created_at ASC, m.id ASC
                LIMIT ? OFFSET ?`,
            )
              .bind(convId, p.limit, p.offset)
              .all();
            return jsonResponse(
              { success: true, ...paginated("messages", results.map(normalizeMessage), countRow.total, p) },
              200,
              cors,
            );
          }

          if (method === "POST") {
            const canSend = await canSendInConversation(env, conv, user);
            if (!canSend) {
              throw new HttpError(
                conv.loan_id
                  ? "Chat is closed because this loan is no longer active"
                  : "Users can only chat during an active borrow request or loan",
                403,
              );
            }
            const body = await readBody(request);
            const text = String(body.text ?? "").trim();
            if (!text) throw new HttpError("Message cannot be empty", 400);
            if (text.length > MAX_MESSAGE_TEXT) {
              throw new HttpError(`Message cannot exceed ${MAX_MESSAGE_TEXT} characters`, 400);
            }
            const inserted = await env.DB.prepare(
              "INSERT INTO messages (conversation_id, sender_id, text) VALUES (?, ?, ?) RETURNING id",
            )
              .bind(convId, user.id, text)
              .first();
            await env.DB.prepare("UPDATE conversations SET updated_at = datetime('now') WHERE id = ?")
              .bind(convId)
              .run();
            const message = await env.DB.prepare(
              `SELECT m.id, m.conversation_id, m.sender_id, m.text, m.is_read, m.created_at,
                      u.full_name AS sender_name, u.avatar AS sender_avatar
                 FROM messages m JOIN users u ON u.id = m.sender_id WHERE m.id = ?`,
            )
              .bind(inserted.id)
              .first();
            return jsonResponse({ success: true, message: normalizeMessage(message) }, 201, cors);
          }
        }

        m = path.match(/^\/api\/chats\/([^/]+)\/read$/);
        if (m && method === "PATCH") {
          const convId = parseId(m[1], "conversation id");
          const conv = await env.DB.prepare("SELECT * FROM conversations WHERE id = ?").bind(convId).first();
          if (!conv) throw new HttpError("Conversation not found", 404);
          const isMember = conv.participant1_id === user.id || conv.participant2_id === user.id;
          if (!isMember && user.role !== "admin") throw new HttpError("Conversation not found", 404);
          await env.DB.prepare(
            "UPDATE messages SET is_read = 1 WHERE conversation_id = ? AND sender_id <> ? AND is_read = 0",
          )
            .bind(convId, user.id)
            .run();
          return jsonResponse({ success: true }, 200, cors);
        }
      }

      return jsonResponse({ success: false, error: "not found", message: "Route not found" }, 404, cors);
    } catch (err) {
      if (err instanceof HttpError) {
        const body = { success: false, message: err.message };
        if (err.code) body.code = err.code;
        return jsonResponse(body, err.status, cors);
      }
      return jsonResponse(
        { success: false, message: err?.message || "Internal server error" },
        500,
        cors,
      );
    }
  },
};
