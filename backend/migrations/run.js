// Runs the SQLite schema then the seed data.
// Usage:  node migrations/run.js
const fs = require("fs");
const path = require("path");
const { db } = require("../src/config/db.config");

const run = async () => {
  const schemaPath = path.join(__dirname, "schema.sql");
  if (!fs.existsSync(schemaPath)) {
    console.error(`Schema file not found: ${schemaPath}`);
    process.exit(1);
  }

  try {
    db.exec(fs.readFileSync(schemaPath, "utf8")); // multi-statement, all-or-nothing
    console.log(`Schema applied: ${path.basename(schemaPath)}`);
  } catch (err) {
    console.error("Schema failed:", err.message);
    process.exitCode = 1;
    return;
  }

  // Seed runs in its own process so it can use async bcrypt hashing.
  require("./seed");
};

run();