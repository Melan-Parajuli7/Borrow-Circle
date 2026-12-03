const path = require("path");
const fs = require("fs");
const Database = require("better-sqlite3");
require("dotenv").config();

// SQLite file lives under backend/data by default (override with SQLITE_PATH).
const DB_PATH =
  process.env.SQLITE_PATH ||
  path.join(__dirname, "..", "..", "data", "borrowcircle.db");

fs.mkdirSync(path.dirname(DB_PATH), { recursive: true });

const db = new Database(DB_PATH);
db.pragma("journal_mode = WAL");
db.pragma("foreign_keys = ON");

// Keep existing SQLite databases upgraded with wallet_balance and 'esewa' method support.
const ensureSchemaUpgrades = () => {
  const userCols = db.prepare("PRAGMA table_info(users)").all();
  if (userCols.length > 0 && !userCols.some((c) => c.name === "wallet_balance")) {
    db.exec(
      "ALTER TABLE users ADD COLUMN wallet_balance DECIMAL(10,2) NOT NULL DEFAULT 100000.00 CHECK (wallet_balance >= 0);",
    );
  }

  const loansTable = db
    .prepare("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'loans'")
    .get();
  if (loansTable?.sql && !loansTable.sql.includes("'esewa'")) {
    db.pragma("foreign_keys = OFF");
    try {
      db.transaction(() => {
        db.exec(`
          CREATE TABLE loans_new (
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
          INSERT INTO loans_new (
            id, request_id, item_id, borrower_id, owner_id, start_date, end_date,
            status, handover_code, handed_over_at, returned_at,
            deposit_amount, insurance_amount, deposit_paid, insurance_paid, deposit_refunded,
            deposit_paid_at, insurance_paid_at, deposit_refunded_at,
            deposit_method, insurance_method, deposit_reference, insurance_reference, refund_reference,
            per_day_charge, rental_days, rental_total, rental_paid, rental_paid_at,
            rental_method, rental_reference, created_at, updated_at
          )
          SELECT
            id, request_id, item_id, borrower_id, owner_id, start_date, end_date,
            status, handover_code, handed_over_at, returned_at,
            deposit_amount, insurance_amount, deposit_paid, insurance_paid, deposit_refunded,
            deposit_paid_at, insurance_paid_at, deposit_refunded_at,
            deposit_method, insurance_method, deposit_reference, insurance_reference, refund_reference,
            per_day_charge, rental_days, rental_total, rental_paid, rental_paid_at,
            rental_method, rental_reference, created_at, updated_at
          FROM loans;
          DROP TABLE loans;
          ALTER TABLE loans_new RENAME TO loans;
          CREATE INDEX IF NOT EXISTS idx_loans_borrower ON loans(borrower_id);
          CREATE INDEX IF NOT EXISTS idx_loans_owner ON loans(owner_id);
          CREATE INDEX IF NOT EXISTS idx_loans_item ON loans(item_id);
          CREATE INDEX IF NOT EXISTS idx_loans_status ON loans(status);
        `);
      })();
    } finally {
      db.pragma("foreign_keys = ON");
    }
  }
};

ensureSchemaUpgrades();

// Small compatibility shim so the existing model code keeps calling
// `pool.query(sql, params)` and reading `{ rows, rowCount }`.
// better-sqlite3 uses `?` placeholders, which matches the ported SQL.
// SQLite only binds numbers/strings/bigints/buffers/null; coerce booleans.
const bind = (params = []) =>
  params.map((p) => {
    if (p === true) return 1;
    if (p === false) return 0;
    return p;
  });

const pool = {
  query: (sql, params = []) => {
    const stmt = db.prepare(sql);
    const isRead = /^\s*SELECT/i.test(sql);
    const args = bind(params);
    if (isRead) {
      const rows = stmt.all(...args);
      return { rows, rowCount: rows.length };
    }
    const info = stmt.run(...args);
    return { rows: [], rowCount: info.changes };
  },
  // INSERT helper: returns { rows: [{ id }], rowCount } so the ported models
  // can read the new row id without a RETURNING clause.
  insert: (sql, params = []) => {
    const info = db.prepare(sql).run(...bind(params));
    const id = info.lastInsertRowid;
    return { rows: id ? [{ id }] : [], rowCount: info.changes };
  },
  connect: async () => ({
    query: (sql, params = []) => pool.query(sql, params),
    release: () => {},
  }),
  end: async () => db.close(),
};

const connectDB = async () => {
  console.log(`Connected to SQLite at ${DB_PATH}`);
};

module.exports = { db, pool, connectDB, DB_PATH };
