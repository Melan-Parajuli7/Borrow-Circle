# BorrowCircle — Switch DB to SQLite + Seed Data (backend + frontend + chat)

## Goal
Replace the **database only** — PostgreSQL/pgAdmin → **SQLite** — and add seed
data. **Application code structure is unchanged**: same routes → controllers →
services → models layering, same files, same API contract. Only the DB layer
(`db.config.js`, SQL dialect inside the existing model files, deps, `.env`,
schema/seed, tests) is touched. The admin web (Dart), mobile app, and `/admin`
routing stay as they are. Comment style is preserved (backend `//`, frontend `///`).

## Scope guard
- **No code restructure.** Files stay where they are; only their SQL is ported to
  SQLite and the `pg`/Sequelize wiring is swapped for `better-sqlite3`.
- No API, Flutter UI, or `/admin` routing changes.
- Seed data is the only functional addition.

## Why this is large
The backend is **raw parameterized SQL** against `pg` with Postgres-only syntax:
`$1` placeholders, `ILIKE`, `::float8`/`::int` casts, `to_char`, `NOW()`,
`SERIAL`, `RETURNING`, `LATERAL`, partial unique indexes, `plpgsql` triggers,
`COUNT(*)::int`. SQLite needs all of these translated. `pg`/`sequelize` deps and
`db.config.js` are replaced. Tests hit a real DB and must be re-pointed.

## Seed data (deterministic, idempotent)
Users (password = `Password123` for all, bcrypt-hashed; admin is role `admin`):
- `admin@patancollege.edu.np` — Admin (role `admin`)
- `milan@patancollege.edu.np` — user
- `sulabh@patancollege.edu.np` — user
- `nabin@patancollege.edu.np` — user

Items (4–5), owned across the users, with pricing columns filled.
Borrows:
- 1–2 **finished** loans (`returned_at` set, `status='returned'`, deposit refunded, review added).
- 1 **pending** borrow request (`status='pending'`) + 1 approved→active loan to show variety.
Chats:
- 1 finished-loan thread (lender↔borrower) with messages.
- 1 admin support thread (user↔admin) with messages.

## Target backend changes (DB layer only)
1. **Deps** (`package.json`): remove `pg`, `pg-hstore`, `sequelize`, `sequelize-cli`;
   add `better-sqlite3`. Everything else stays.
2. **`src/config/db.config.js`**: open a `better-sqlite3` DB file
   (`backend/data/borrowcircle.db`), export `db` + a `connectDB()` that logs.
   WAL on, foreign_keys on. Same export shape so callers keep working.
3. **Schema**: new `migrations/schema.sql` (SQLite) for all existing tables
   (`users`, `items`, `borrow_requests`, `loans`, `reviews`, `conversations`,
   `messages`, `refresh_tokens`) with `AUTOINCREMENT`, `CHECK`s, indexes.
   `migrations/seed.js` inserts seed data (idempotent). `migrations/run.js` runs
   schema + seed.
4. **Existing model files only** (`user/items/borrowrequests/loan/review/chat/
   refreshToken/admin`): translate the SQL in place to `better-sqlite3`
   (`?` placeholders, `.get/.all/.run`, `LIKE` for `ILIKE`, drop `::casts`,
   `to_char`→`YYYY-MM-DD` strings, `NOW()`→`datetime('now')`, `SERIAL`→
   `INTEGER PRIMARY KEY AUTOINCREMENT`, `RETURNING`→`INSERT`+`lastInsertRowid`,
   `LATERAL`→subquery, partial indexes→`CREATE UNIQUE INDEX ... WHERE`,
   triggers→app-side or SQLite `TRIGGER`, transactions via `db.transaction`).
   File names, exports, and function signatures do **not** change.
5. **Services/controllers**: logic untouched; only `23505`→`SQLITE_CONSTRAINT`
   checks and date handling adjust.
6. **Tests** (`tests/*` + `helpers/purge.js`): point at a temp SQLite file,
   `DELETE FROM` between runs, update constraint handling; same assertions.
7. **`.env`**: replace `DB_*` with `SQLITE_PATH=./data/borrowcircle.db`.

## Frontend changes
- **None.** API contract is identical, so `app_constants.dart`, chat, and `/admin`
  routing are untouched. Just verify the app still builds/tests against the
  SQLite-backed backend.

## Steps (small, verifiable, one commit each — repo style)
1. `chore: swap pg/sequelize for better-sqlite3` — deps + `db.config.js` + `.env`.
2. `feat: add sqlite schema and seed` — `migrations/schema.sql`, `migrations/seed.js`,
   `migrations/run.js` (schema+seed): 4 users / items / borrows / chats.
3. `refactor: port existing models to sqlite` — translate SQL in place in the 8
   model files (no file/signature changes).
4. `refactor: align services with sqlite` — constraint error codes, dates.
5. `test: re-point tests to sqlite` — helpers/purge + 4 test files; `npm test` green.
6. `chore: verify frontend + chat` — `flutter analyze lib`, `flutter test`,
   `flutter build web`; chat + admin support chat still pass.
7. `docs: update README (sqlite, seed, run steps)`.

## Constraints
- Do **not** change the Express API contract, the Flutter mobile UI, or `/admin`
  routing. Only the DB layer + seed + tests + docs change.
- Keep parameterized queries (no string interpolation of values) for safety.
- Preserve comment style (backend `//`, frontend `///`).
- Seed is idempotent and deterministic (fixed ids/emails).

## Out of scope
- No new features beyond seed data. No dependency upgrades unrelated to the DB swap.
- No Postgres support retained (full replacement).