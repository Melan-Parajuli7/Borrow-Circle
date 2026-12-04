# Cloudflare D1 + Wrangler Hosting Plan (Admin + Backend)

## Goal
Host the admin dashboard and backend on Cloudflare (D1 + Wrangler) while keeping the Flutter frontend running locally/unhosted. Ensure local dev can push/read data to the same D1 database through the backend API, including account creation.

## Current State
- Backend uses PostgreSQL (`pg`/Sequelize) via `backend/src/config/db.config.js`.
- Admin is a Vite/React app (`admin/`) calling backend REST API.
- Frontend is Flutter (`frontend/`), not to be hosted.

## Scope
1. **Database**: Migrate from Postgres to Cloudflare D1 (SQLite).
2. **Backend**: Run as a Cloudflare Worker (or Node server proxying to D1) using Wrangler; expose REST API.
3. **Admin**: Build static assets and deploy to Cloudflare Pages/Workers, pointing at backend API.
4. **Local dev**: Backend in dev mode still writes to D1 (remote or local D1) so data is shared.
5. **Account flow**: `POST /api/users` (or auth register) creates account in D1 and returns token.

## Phase 1 — D1 Setup
- Create D1 database: `wrangler d1 create borrow-circle-db`
- Add binding in `wrangler.toml`:
  ```toml
  [[d1_databases]]
  binding = "DB"
  database_name = "borrow-circle-db"
  database_id = "<id>"
  ```
- Port schema/migrations from `backend/migrations/*.sql` to D1-compatible SQL.
- Run: `wrangler d1 execute borrow-circle-db --file=./schema.sql`

## Phase 2 — Backend Migration
- Replace `pg`/Sequelize pool with D1 binding access (`env.DB`).
- Update models/services to use D1 queries (prepared statements).
- Keep Express routes/controllers; adapt DB calls.
- Add `wrangler.toml` with `[vars]` for JWT secret, CORS origin (admin URL).
- Dev: `wrangler dev` (local D1) or `--remote` to hit shared D1.

## Phase 3 — Account API
- Ensure `POST /api/auth/register` (or `/api/users`) inserts into D1 `users` table.
- Hash password (bcryptjs), issue JWT.
- Admin login uses same endpoint.

## Phase 4 — Admin Hosting
- Set `VITE_API_URL` to deployed backend URL.
- Build: `npm run build` in `admin/`.
- Deploy: `wrangler pages deploy dist` or Cloudflare Pages.
- Configure CORS on backend to allow admin origin.

## Phase 5 — Local ↔ D1 Sync
- Local backend (wrangler dev --remote) reads/writes same D1.
- Frontend (Flutter) points `baseUrl` to local or deployed backend; data persists to D1.

## Phase 6 — Verification
- Create account via API → verify row in D1 (`wrangler d1 execute ... "SELECT * FROM users"`).
- Admin login with created account.
- Frontend fetches data from D1-backed API.

## Risks / Notes
- D1 is SQLite: adjust SQL (no Postgres-specific types).
- File uploads (multer) need R2 or external storage; D1 stores metadata only.
- Secrets via `wrangler secret put`.

## Out of Scope
- Hosting Flutter frontend.
- Mobile app store deployment.
