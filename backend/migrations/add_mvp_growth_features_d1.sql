-- D1 (SQLite) incremental migration for an existing BorrowCircle D1 database.
-- Run with:
--   npx wrangler d1 execute borrow-circle-db --remote --file=migrations/add_mvp_growth_features_d1.sql

ALTER TABLE users ADD COLUMN student_id_url TEXT;
ALTER TABLE users ADD COLUMN student_id_status TEXT NOT NULL DEFAULT 'unverified';
ALTER TABLE users ADD COLUMN overdue_strikes INTEGER NOT NULL DEFAULT 0;
ALTER TABLE users ADD COLUMN is_banned INTEGER NOT NULL DEFAULT 0;
ALTER TABLE users ADD COLUMN ban_reason TEXT;

ALTER TABLE items ADD COLUMN min_borrower_rating REAL NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN pickup_zone TEXT;
ALTER TABLE items ADD COLUMN is_exam_essential INTEGER NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN is_featured INTEGER NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN sponsor_label TEXT;

ALTER TABLE loans ADD COLUMN handover_photo_url TEXT;
ALTER TABLE loans ADD COLUMN return_photo_url TEXT;
ALTER TABLE loans ADD COLUMN late_days INTEGER NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN late_fee REAL NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN deposit_forfeited INTEGER NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS disputes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  loan_id INTEGER NOT NULL,
  reporter_id INTEGER NOT NULL,
  reason TEXT NOT NULL,
  description TEXT,
  evidence_photo_url TEXT,
  status TEXT NOT NULL DEFAULT 'open',
  resolution TEXT,
  admin_notes TEXT,
  resolved_by INTEGER,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS user_reports (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  reporter_id INTEGER NOT NULL,
  reported_user_id INTEGER NOT NULL,
  reason TEXT NOT NULL,
  details TEXT,
  status TEXT NOT NULL DEFAULT 'open',
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS blocked_users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  blocker_id INTEGER NOT NULL,
  blocked_id INTEGER NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE (blocker_id, blocked_id)
);

CREATE TABLE IF NOT EXISTS wanted_requests (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  requester_id INTEGER NOT NULL,
  title TEXT NOT NULL,
  category TEXT,
  notes TEXT,
  needed_from TEXT,
  needed_to TEXT,
  status TEXT NOT NULL DEFAULT 'open',
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
