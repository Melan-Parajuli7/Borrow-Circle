-- ============================================================================
-- BorrowCircle - SQLite schema
-- Full replacement for the old PostgreSQL schema. All tables, CHECKs and
-- indexes the app relies on. Dates are stored as TEXT (YYYY-MM-DD or ISO).
-- Safe to run repeatedly: every statement uses IF NOT EXISTS.
-- ============================================================================

PRAGMA foreign_keys = ON;

-- users ----------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    full_name     VARCHAR(100) NOT NULL,
    email         VARCHAR(255) NOT NULL UNIQUE,
    password      VARCHAR(255) NOT NULL,
    avatar        VARCHAR(255),
    role          VARCHAR(20)  NOT NULL DEFAULT 'user'
                  CHECK (role IN ('user', 'admin')),
    wallet_balance DECIMAL(10,2) NOT NULL DEFAULT 100000.00 CHECK (wallet_balance >= 0),
    created_at    TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at    TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_users_role ON users(role);

-- items ----------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS items (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    title           VARCHAR(150) NOT NULL,
    description     TEXT,
    category        VARCHAR(50),
    `condition`     VARCHAR(20)  NOT NULL DEFAULT 'good'
                    CHECK (`condition` IN ('new','like_new','good','fair','poor')),
    image_url       VARCHAR(255),
    is_group_item   BOOLEAN      NOT NULL DEFAULT 0,
    group_name      VARCHAR(100),
    is_available    BOOLEAN      NOT NULL DEFAULT 1,
    owner_id        INTEGER      NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    item_value      DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (item_value >= 0),
    deposit_amount  DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (deposit_amount >= 0),
    per_day_charge  DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (per_day_charge >= 0),
    insurance_amount DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (insurance_amount >= 0),
    insurance_type  VARCHAR(20)  NOT NULL DEFAULT 'per_loan'
                    CHECK (insurance_type IN ('per_loan','per_day','per_week')),
    created_at      TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at      TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_items_owner ON items(owner_id);
CREATE INDEX IF NOT EXISTS idx_items_category ON items(category);
CREATE INDEX IF NOT EXISTS idx_items_condition ON items(`condition`);
CREATE INDEX IF NOT EXISTS idx_items_available ON items(is_available);

-- borrow_requests ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS borrow_requests (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    item_id       INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
    requester_id  INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    start_date    TEXT NOT NULL,
    end_date      TEXT NOT NULL,
    status        VARCHAR(20) NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending','approved','rejected','cancelled')),
    message       TEXT,
    created_at    TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at    TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_requests_item ON borrow_requests(item_id);
CREATE INDEX IF NOT EXISTS idx_requests_requester ON borrow_requests(requester_id);
CREATE INDEX IF NOT EXISTS idx_requests_status ON borrow_requests(status);

-- loans ----------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS loans (
    id                INTEGER PRIMARY KEY AUTOINCREMENT,
    request_id        INTEGER NOT NULL UNIQUE REFERENCES borrow_requests(id) ON DELETE CASCADE,
    item_id           INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
    borrower_id       INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    owner_id          INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    start_date        TEXT NOT NULL,
    end_date          TEXT NOT NULL,
    status            VARCHAR(20) NOT NULL DEFAULT 'active'
                      CHECK (status IN ('active','returned','overdue')),
    handover_code     VARCHAR(6),
    handed_over_at    TEXT,
    returned_at       TEXT,
    deposit_amount    DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (deposit_amount >= 0),
    insurance_amount  DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (insurance_amount >= 0),
    deposit_paid      BOOLEAN NOT NULL DEFAULT 0,
    insurance_paid    BOOLEAN NOT NULL DEFAULT 0,
    deposit_refunded  BOOLEAN NOT NULL DEFAULT 0,
    deposit_paid_at      TEXT,
    insurance_paid_at    TEXT,
    deposit_refunded_at  TEXT,
    deposit_method    VARCHAR(20) CHECK (deposit_method IS NULL OR deposit_method IN ('wallet','card','bank','esewa')),
    insurance_method  VARCHAR(20) CHECK (insurance_method IS NULL OR insurance_method IN ('wallet','card','bank','esewa')),
    deposit_reference    VARCHAR(120),
    insurance_reference  VARCHAR(120),
    refund_reference     VARCHAR(120),
    per_day_charge    DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (per_day_charge >= 0),
    rental_days       INTEGER NOT NULL DEFAULT 0 CHECK (rental_days >= 0),
    rental_total      DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (rental_total >= 0),
    rental_paid       BOOLEAN NOT NULL DEFAULT 0,
    rental_paid_at    TEXT,
    rental_method     VARCHAR(20) CHECK (rental_method IS NULL OR rental_method IN ('wallet','card','bank','esewa')),
    rental_reference  VARCHAR(120),
    created_at        TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at        TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_loans_borrower ON loans(borrower_id);
CREATE INDEX IF NOT EXISTS idx_loans_owner ON loans(owner_id);
CREATE INDEX IF NOT EXISTS idx_loans_item ON loans(item_id);
CREATE INDEX IF NOT EXISTS idx_loans_status ON loans(status);

-- refresh_tokens -------------------------------------------------------------
CREATE TABLE IF NOT EXISTS refresh_tokens (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id     INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash  VARCHAR(64) NOT NULL,
    expires_at  TEXT NOT NULL,
    revoked     BOOLEAN NOT NULL DEFAULT 0,
    created_at  TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_refresh_hash ON refresh_tokens(token_hash);
CREATE INDEX IF NOT EXISTS idx_refresh_user ON refresh_tokens(user_id);

-- reviews --------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reviews (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    loan_id      INTEGER NOT NULL REFERENCES loans(id) ON DELETE CASCADE,
    reviewer_id  INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    reviewee_id  INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    rating       INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment      TEXT,
    created_at   TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE (loan_id, reviewer_id)
);
CREATE INDEX IF NOT EXISTS idx_reviews_reviewee ON reviews(reviewee_id);
CREATE INDEX IF NOT EXISTS idx_reviews_reviewer ON reviews(reviewer_id);

-- conversations --------------------------------------------------------------
CREATE TABLE IF NOT EXISTS conversations (
    id               INTEGER PRIMARY KEY AUTOINCREMENT,
    loan_id          INTEGER REFERENCES loans(id) ON DELETE SET NULL,
    item_id          INTEGER REFERENCES items(id) ON DELETE SET NULL,
    participant1_id  INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    participant2_id  INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at       TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at       TEXT NOT NULL DEFAULT (datetime('now')),
    CHECK (participant1_id <> participant2_id),
    CHECK (
        (loan_id IS NOT NULL AND item_id IS NULL) OR
        (loan_id IS NULL AND item_id IS NOT NULL) OR
        (loan_id IS NULL AND item_id IS NULL)
    )
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_conversations_loan_unique
    ON conversations (loan_id, participant1_id, participant2_id)
    WHERE loan_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_conversations_item_unique
    ON conversations (item_id, participant1_id, participant2_id)
    WHERE item_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_conversations_admin_unique
    ON conversations (participant1_id, participant2_id)
    WHERE loan_id IS NULL AND item_id IS NULL;
CREATE INDEX IF NOT EXISTS idx_conversations_loan ON conversations(loan_id);
CREATE INDEX IF NOT EXISTS idx_conversations_item ON conversations(item_id);
CREATE INDEX IF NOT EXISTS idx_conversations_participants
    ON conversations(participant1_id, participant2_id);

-- messages -------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS messages (
    id               INTEGER PRIMARY KEY AUTOINCREMENT,
    conversation_id  INTEGER NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    sender_id        INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    text             TEXT NOT NULL CHECK (length(text) BETWEEN 1 AND 5000),
    is_read          BOOLEAN NOT NULL DEFAULT 0,
    created_at       TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_messages_conversation
    ON messages(conversation_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_messages_unread
    ON messages(conversation_id) WHERE is_read = 0;