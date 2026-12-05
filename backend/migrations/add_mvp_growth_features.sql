-- ============================================================================
-- BorrowCircle - MVP & Growth Features Migration (PostgreSQL)
-- Safe & idempotent: re-running is a no-op.
-- ============================================================================

ALTER TABLE users ADD COLUMN IF NOT EXISTS student_id_url TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS student_id_status VARCHAR(20) NOT NULL DEFAULT 'unverified';
ALTER TABLE users ADD COLUMN IF NOT EXISTS overdue_strikes INTEGER NOT NULL DEFAULT 0;
ALTER TABLE users ADD COLUMN IF NOT EXISTS is_banned BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS ban_reason TEXT;

ALTER TABLE items ADD COLUMN IF NOT EXISTS min_borrower_rating DECIMAL(3,2) NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN IF NOT EXISTS pickup_zone VARCHAR(100);
ALTER TABLE items ADD COLUMN IF NOT EXISTS is_exam_essential BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE items ADD COLUMN IF NOT EXISTS is_featured BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE items ADD COLUMN IF NOT EXISTS sponsor_label VARCHAR(100);

ALTER TABLE loans ADD COLUMN IF NOT EXISTS handover_photo_url TEXT;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS return_photo_url TEXT;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS late_days INTEGER NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS late_fee DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS deposit_forfeited BOOLEAN NOT NULL DEFAULT FALSE;

CREATE TABLE IF NOT EXISTS disputes (
  id SERIAL PRIMARY KEY,
  loan_id INTEGER NOT NULL REFERENCES loans(id) ON DELETE CASCADE,
  reporter_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reason VARCHAR(40) NOT NULL,
  description TEXT,
  evidence_photo_url TEXT,
  status VARCHAR(20) NOT NULL DEFAULT 'open',
  resolution VARCHAR(30),
  admin_notes TEXT,
  resolved_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS user_reports (
  id SERIAL PRIMARY KEY,
  reporter_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reported_user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reason VARCHAR(80) NOT NULL,
  details TEXT,
  status VARCHAR(20) NOT NULL DEFAULT 'open',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS blocked_users (
  id SERIAL PRIMARY KEY,
  blocker_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  blocked_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (blocker_id, blocked_id)
);

CREATE TABLE IF NOT EXISTS wanted_requests (
  id SERIAL PRIMARY KEY,
  requester_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title VARCHAR(160) NOT NULL,
  category VARCHAR(80),
  notes TEXT,
  needed_from DATE,
  needed_to DATE,
  status VARCHAR(20) NOT NULL DEFAULT 'open',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
