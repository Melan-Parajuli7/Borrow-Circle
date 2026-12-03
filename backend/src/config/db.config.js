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