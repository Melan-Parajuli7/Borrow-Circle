# BorrowCircle

**A Campus Item Lending Platform — Mobile App + REST API + Admin Dashboard**

BorrowCircle is a full-stack platform where university students lend and borrow academic and project-related items (calculators, textbooks, lab equipment, sports gear) in a structured, trackable, and accountable way — replacing informal WhatsApp-group lending.

The repository contains **three systems** that work together:

| # | System | Folder | Technology | Runs on |
|---|--------|--------|------------|---------|
| 1 | **Mobile App (Frontend)** | `frontend/` | Flutter (Dart) | Android emulator / device |
| 2 | **Backend API** | `backend/` | Node.js + Express + SQLite | `http://localhost:3000` |
| 3 | **Admin Dashboard** | `frontend/` (Flutter web) | Flutter (Dart) | `flutter run -d chrome` / `flutter build web` |

---

## 1. Project Overview

### The Problem
Students frequently need an item for only a few days but do not want to buy it. Today they rely on WhatsApp groups or personal contacts, which offer **no tracking, no accountability, and no record** of who has what, when it is due, or whether it came back.

### The Solution
BorrowCircle provides a complete lending workflow with proof-of-handover:

- **Peer-to-Peer lending** (student → student)
- **Peer-to-Group lending** (e.g. IoT Club, Robotics Club — items owned by a club)
- **Full loan workflow:** `Request → Approve → Handover → Return → Review`
- **Secure handover** with a one-time code / QR code
- **Dashboards** for active loans, overdue items, and requests

### Key Features

- Registration & login restricted to allowed college email domains
- List items (personal or group-owned) with photos
- Search and filter available items by keyword / category / condition
- Send borrow requests for specific date ranges
- Approve / reject requests (owner-side, plus admin override)
- QR code or one-time code for handover confirmation
- Return confirmation and overdue detection
- Reviews and star ratings after completed loans
- Active loans dashboard, "My Requests", "My Listings"
- In-app chat for loan coordination and admin support
- Camera / fingerprint login, calendar view of loan dates, notifications
- Admin dashboard for users, items, requests, loans, reviews, and support chats

---

## 2. The Three Systems (Detailed)

### 2.1 Frontend — Flutter Mobile App (`frontend/`)

The student-facing mobile application, built with **Flutter** and organised with the **MVVM** (Model–View–ViewModel) pattern and **Provider** state management.

**Architecture:**

```
View (Screen) → ViewModel (ChangeNotifier) → Repository → ApiClient → Express API
```

- `lib/main.dart` — composition root: builds the object graph (ApiClient, repositories, ViewModels) and runs the app
- `lib/app.dart` — `MaterialApp`, theme, named routes
- `lib/core/` — constants (API base URL, colors), `api_client.dart` (HTTP + token refresh), `app_exception.dart`
- `lib/data/` — models and repository implementations for every feature
- `lib/presentation/` — screens, viewmodels, widgets, theme, routes, utils

**Main screens:** splash, welcome/auth, home item feed, all items, item details, make request, add item, handover (QR display), QR scanner, return item, review, requests, loans, my listings, groups, chat, conversation list, notifications, calendar, tasks, map, profile, account.

**Main packages** (from `pubspec.yaml`): `http`, `provider`, `shared_preferences`, `image_picker`, `qr_flutter`, `mobile_scanner`, `table_calendar`, `add_2_calendar`, `google_maps_flutter`, `local_auth`, `intl`.

**How it talks to the backend:** every network call goes through `lib/core/network/api_client.dart`, which attaches the JWT, transparently refreshes an expired token on `401`, and maps HTTP errors to typed exceptions. The server address is a single constant:

```dart
// lib/core/constants/app_constants.dart
static const String baseUrl = 'http://10.0.2.2:5000';
```

| Target | Value to use |
|--------|--------------|
| Android emulator | `http://10.0.2.2:5000` (default — `10.0.2.2` = host machine's `localhost`) |
| iOS simulator | `http://localhost:5000` |
| Physical device | Your computer's LAN IP, e.g. `http://192.168.x.x:5000` |

> **Note:** the app expects port **5000**, while the backend's default is **3000** (see `backend/.env`). Align them — either set `PORT=5000` in `backend/.env` or change `baseUrl` to port `3000` — before running the app.

---

### 2.2 Backend — Node.js / Express REST API (`backend/`)

The single source of truth for all data, exposed as a REST API. Plain **Express 5** with **raw parameterized SQL** executed against **SQLite** through `better-sqlite3`.

**Folder layout of `backend/src/`:**

| Folder | Responsibility |
|--------|----------------|
| `config/` | `config.js` (env access), `db.config.js` (SQLite `better-sqlite3` connection + `pool.query` shim), `multer.config.js` (image uploads), `tokenConfig.js` (token expiry) |
| `routes/` | URL definitions per resource, mounted under `/api/*` in `app.js` |
| `controllers/` | HTTP layer: read `req`, call services, send JSON responses |
| `services/` | business logic and validation |
| `models/` | all SQL queries (`pool.query`) — the only files that touch the database |
| `middlewares/` | `auth.middleware.js` (`protect`, `restrictTo`), `error.middleware.js` |
| `utils/` | `appError.js` (typed HTTP errors), `emailValidator.js` (domain allow-list) |

**Database:** SQLite file at `backend/data/borrowcircle.db` (override with `SQLITE_PATH`). Schema + seed run with `node migrations/run.js` — creates all tables and inserts 4 users (admin + 3), 4–5 items, finished + pending + active borrows, reviews and chat threads. The seed is idempotent (skipped if users already exist).

**API surface** (mounted in `src/app.js`):

| Base path | What it covers |
|-----------|----------------|
| `/api/users` | register, login, logout, logout-all, refresh, `me` (get/update profile + avatar), change password |
| `/api/items` | list/search/filter items, `my` listings, get one, create/update/delete (image upload) |
| `/api/requests` | create request, `my` requests, `incoming` requests, get one, approve / reject / cancel |
| `/api/loans` | create loan from an approved request, `borrowing`, `lending`, get one, handover, return |
| `/api/reviews` | create review, `received`, `given`, reviews of a user, reviews of a loan |
| `/api/chats` | conversations: list `my`, start admin/loan conversation, get/send messages, mark read |
| `/api/admin` | admin-only: dashboard stats, users (list/detail/role/delete), items, requests (approve/reject), loans, reviews, support chats |
| `/health` | unauthenticated health check |

**Cross-cutting behaviour:**

- **Auth:** JWT access token (15 min) + refresh token (7 days). The access token is sent as an httpOnly cookie and is also accepted as `Authorization: Bearer <token>` (needed by the mobile app). Refresh tokens are stored **hashed** in the `refresh_tokens` table and can be revoked individually or per user.
- **Email rules:** registration is limited to the domains in `ALLOWED_EMAIL_DOMAINS` (`patancollege.edu.np`, `study.beds.ac.uk`); exact-domain matching blocks look-alikes.
- **Email sending:** Nodemailer with Gmail OAuth2 credentials from `.env` (verification / notification mails).
- **Uploads:** Multer disk storage into `backend/uploads/profile_pics/` and `backend/uploads/items_images/`, images only (jpg/png/gif/webp), 5 MB max per file, served statically at `/uploads/...`.
- **CORS:** allows cross-origin calls with credentials so the auth cookies travel with requests (needed by the Flutter web admin when served on a different port than the API).
- **Logging:** `morgan` request logging. Errors funnel through a central error middleware returning `{ success: false, message }`.

---

### 2.3 Admin Dashboard — Flutter Web (`frontend/`)

A browser dashboard for the team/moderators to oversee the whole platform,
reimplemented in **Dart** inside the Flutter app under
`frontend/lib/presentation/screens/admin/` (web-only — no admin screens are
added to the mobile navigation). It follows the same **MVVM** pattern as the
mobile app (View → ViewModel → Repository → ApiClient → Express API), reuses
the existing `app_theme` (primary teal `#0F766E`), and is shipped as the
Flutter web build via `flutter build web` (output in `build/web`, servable by
any static file host) or run with `flutter run -d chrome`.

**Auth model:** login at `/admin/login` sets the same httpOnly session cookies
via `POST /api/users/login`; token refresh on expiry is handled transparently
by `ApiClient`. The admin login **UI** is separate from the mobile login
(`/auth`, which is unchanged), but the auth/account **backend is shared**:
admins are ordinary `users` rows with `role = 'admin'`, and every
`/api/admin/*` route is guarded by `restrictTo('admin')` — regular users get a
`403`. There is no separate admin account table or token type.

**Pages:**

| Route | What it does |
|-------|--------------|
| `/admin/login` | Email + password sign-in (cookies), separate from the mobile login |
| `/admin/dashboard` | Platform counters + newest users / items / requests / loans |
| `/admin/users`, `/admin/users/:id` | All accounts: search, role filter; change role, delete (blocked with loan history), view owned items |
| `/admin/items`, `/admin/items/:id` | All listings: search, category / condition / availability filters, delete |
| `/admin/requests`, `/admin/requests/:id` | All requests: status filter, **approve / reject** (admin override) |
| `/admin/loans`, `/admin/loans/:id` | All loans: stage / status filters; full record incl. handover code |
| `/admin/reviews`, `/admin/reviews/:id` | All reviews: rating filter, **delete** for moderation |
| `/admin/support-chats`, `/admin/support-chats/:id` | Conversations between users and admins only (private user-to-user chats are never listed) |

---

## 3. Tech Stack

| Layer | Technology |
|-------|------------|
| Mobile app | Flutter (Dart SDK ^3.13.4), Provider (MVVM) |
| Backend API | Node.js, Express 5 |
| Database | SQLite (via `better-sqlite3`) |
| Auth | JWT (httpOnly cookies) + bcrypt password hashing + refresh-token rotation |
| Admin panel | Flutter web (Dart), Provider (MVVM) |
| File storage | Local disk (`backend/uploads/`) via Multer |
| Email | Nodemailer (Gmail OAuth2) |
| Design | Figma |
| Testing | Postman + manual testing |

---

## 4. System Requirements

### Software

| Component | Requirement |
|-----------|-------------|
| **Node.js** | 18 LTS or newer (backend) |
| **npm** | 9+ (bundled with Node.js, backend) |
| **SQLite** | built into `better-sqlite3` — no separate server to install |
| **Flutter SDK** | 3.13+ / Dart ^3.13.4 (mobile app) |
| **Android Studio** (or VS Code + Flutter extension) | for emulator/device builds |
| **Git** | to clone the repository |

### Hardware (minimum)

- 8 GB RAM (16 GB recommended — Android emulator + Node + browser)
- ~10 GB free disk space (SDKs, `node_modules`, build outputs)
- Internet access for `npm install` / `flutter pub get`

### Ports that must be free

| Port | Used by |
|------|---------|
| `3000` | Backend API (configurable via `PORT` in `backend/.env`) |
| `5000` | Port the Flutter app is configured to call (`app_constants.dart`) — keep the API and this value in sync |

---

## 5. How to Install

### Step 0 — Clone the repository

```bash
git clone <repository-url>
cd BorrowCircle
```

### Step 1 — Database (SQLite)

No database server to install — the backend creates a SQLite file at `backend/data/borrowcircle.db` on first run. The schema + seed data are applied with `node migrations/run.js` (Step 2).

Create `backend/.env` (copy the existing one and adjust if needed):

```env
# Server
PORT=3000
NODE_ENV=development

# Database (SQLite file, relative to backend/)
SQLITE_PATH=./data/borrowcircle.db

# Allowed college email domains (comma separated)
ALLOWED_EMAIL_DOMAINS=patancollege.edu.np,study.beds.ac.uk

# JWT secrets (two DIFFERENT random values)
JWT_ACCESS_SECRET=<random-64-char-string>
JWT_REFRESH_SECRET=<another-random-64-char-string>

# Nodemailer (Gmail OAuth2) settings
CLIENT_ID=<google-oauth-client-id>
CLIENT_SCERET=<google-oauth-client-secret>
REFRESH_TOKEN=<google-oauth-refresh-token>
EMAIL_USER=<gmail-address>
```

> **Security:** keep `.env` out of commits (it is listed in `backend/.gitignore`). Rotate the JWT secrets before any public deployment.

### Step 2 — Backend API

```bash
cd backend
npm install
node migrations/run.js   # create SQLite schema + seed data (idempotent)
npm start                # nodemon server.js — starts on http://localhost:3000
```

The server opens the SQLite database **before** it starts listening (`server.js` awaits `connectDB()`). The schema + seed run is idempotent: it creates `backend/data/borrowcircle.db` with all tables and inserts 4 users (admin + 3), 4–5 items, finished + pending + active borrows, reviews and chat threads; re-running is a no-op once users exist.

Verify: open `http://localhost:3000/health` — you should see `{"status":"ok", ...}`.

Run the test suite (real services against the real database):

```bash
npm test
```

### Step 3 — Admin Dashboard (Flutter web)

```bash
cd frontend
flutter pub get
flutter run -d chrome          # admin login at http://localhost:<port>/admin/login
# or, for a static deploy:
flutter build web              # output in build/web
```

Promote yourself (or any account) to admin once the backend is running:

```sql
UPDATE users SET role = 'admin' WHERE id = <your user id>;
```

### Step 4 — Flutter Mobile App

```bash
cd frontend
flutter pub get
flutter run                # pick an Android emulator / connected device
```

Set the correct host in `frontend/lib/core/constants/app_constants.dart` before running:

```dart
static const String baseUrl = 'http://10.0.2.2:3000'; // Android emulator
// iOS simulator: http://localhost:5000
// Physical device: http://<your-LAN-ip>:5000
```

Remember to keep the port aligned with the backend's `PORT` (default `3000`) — either change this constant or set `PORT=5000` in `backend/.env`.

### Install in one glance

| System | Commands |
|--------|----------|
| Backend | `cd backend && npm install && node migrations/run.js && npm start` |
| Admin (Flutter web) | `cd frontend && flutter pub get && flutter run -d chrome` |
| Admin (static build) | `cd frontend && flutter build web` |
| Mobile | `cd frontend && flutter pub get && flutter run` |

---

## 6. Folder Structure

```
BorrowCircle/
├── README.md                     ← this file (main project documentation)
├── backend/                      ← SYSTEM 2: Node.js / Express REST API
│   ├── migrations/
│   │   ├── schema.sql            # SQLite schema (all tables, indexes)
│   │   ├── seed.js               # idempotent seed data (users, items, borrows, chats)
│   │   └── run.js                # runner: node migrations/run.js (schema + seed)
│   ├── src/
│   │   ├── app.js                # Express app: middleware, CORS, route mounting
│   │   ├── config/
│   │   │   ├── config.js         # central access to every env variable
│   │   │   ├── db.config.js      # SQLite (better-sqlite3) connection + pool.query shim
│   │   │   ├── multer.config.js  # image upload storage & limits
│   │   │   └── tokenConfig.js    # access/refresh token expiry values
│   │   ├── controllers/          # user, item, borrowRequests, loan, review, chat, admin
│   │   ├── middlewares/          # auth (protect, restrictTo), error handler
│   │   ├── models/               # all SQL queries per table
│   │   ├── routes/               # route definitions mounted under /api
│   │   ├── services/             # business logic
│   │   └── utils/                # AppError, email validation
│   ├── uploads/                  # user-uploaded images (profile_pics, items_images)
│   ├── .env                      # environment variables (NOT for sharing)
│   ├── package.json
│   └── server.js                 # entry point: connect DB → listen on PORT
│
├── frontend/                     ← SYSTEM 1: Flutter mobile app (MVVM) +
│   │                             # web-only admin dashboard
│   ├── lib/
│   │   ├── main.dart             # entry point: dependency injection + runApp
│   │   ├── app.dart              # MaterialApp, theme, named routes
│   │   ├── core/
│   │   │   ├── constants/        # app_constants (base URL), colors, static data
│   │   │   └── network/          # api_client.dart, app_exception.dart
│   │   ├── data/
│   │   │   ├── models/           # item, loan, request, review, user, chat...
│   │   │   │                     # (+ admin_*.dart)
│   │   │   ├── repositories/     # feature repositories (API implementations)
│   │   │   │                     # (+ admin_repository.dart)
│   │   │   └── services/         # chat service
│   │   └── presentation/
│   │       ├── routes/           # app_routes.dart (+ admin_routes.dart)
│   │       ├── screens/          # all app screens + screens/admin/ (web-only)
│   │       │                     # admin login, dashboard, users, items,
│   │       │                     # requests, loans, reviews, support chats
│   │       ├── viewmodels/       # ChangeNotifier state holders per feature
│   │       │                     # (+ admin_*_viewmodel.dart)
│   │       ├── widgets/          # reusable UI components
│   │       │                     # (+ widgets/admin/)
│   │       ├── theme/            # app_theme.dart
│   │       └── utils/            # validators, formatting, receipts
│   ├── assets/                   # images & app icon
│   ├── web/                      # Flutter web target (admin build output)
│   ├── test/
│   ├── pubspec.yaml              # Flutter dependencies
│   ├── API_DOCS.md               # REST API reference
│   ├── INTEGRATION.md            # how the app connects to the backend
│   └── README.md                 # frontend-specific docs
└── .git/ , .kilo/                # tooling folders
```

---

## 7. Database Connection

### How the backend connects

All database access is centralised in **`backend/src/config/db.config.js`**. It creates one `pg` `Pool` from environment variables and exports it; every model file imports that pool and runs parameterized queries (`pool.query(sql, values)`), so there is exactly one place where credentials and connection settings live.

```js
const pool = new Pool({
    host:     process.env.DB_HOST,
    user:     process.env.DB_USER,
    port:     process.env.DB_PORT,
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME,
});
```

`server.js` calls `connectDB()` **before** `app.listen(...)`:

1. It borrows a client from the pool and runs a trivial connection test.
2. On success it logs `Connected to Database <DB_NAME>` and the HTTP server starts.
3. On failure it logs the error and **exits the process** (`process.exit(1)`) — the API never runs in a "half-connected" state.

Because it is a *pool*, concurrent requests reuse a small set of connections instead of opening one per request.

### Environment variables used for the connection

| Variable | Purpose | Example |
|----------|---------|---------|
| `SQLITE_PATH` | Path to the SQLite file (relative to `backend/`) | `./data/borrowcircle.db` |

Read in `src/config/db.config.js`. No host/port/user/password needed — SQLite is a local file.

### Tables used by the application

| Table | Purpose |
|-------|---------|
| `users` | accounts: `full_name`, `email`, `password` (bcrypt hash), `role` (`user`/`admin`), `avatar`, timestamps |
| `items` | listings: `title`, `description`, `image_url`, `category`, `condition`, `owner_id`, `is_group_item`, `group_name`, `is_available` |
| `borrow_requests` | `item_id`, `requester_id`, `start_date`, `end_date`, `message`, `status` (pending / approved / rejected / cancelled) |
| `loans` | created from an approved request: `request_id`, `item_id`, `borrower_id`, `owner_id`, dates, `handover_code`, `handed_over_at`, `returned_at`, `status` (active / overdue / returned) |
| `reviews` | post-return ratings: `loan_id`, `reviewer_id`, `reviewee_id`, `rating`, `comment` |
| `conversations` | chat threads scoped to a loan, an item, or admin support (`participant1_id`, `participant2_id`) |
| `messages` | chat messages: `conversation_id`, `sender_id`, `text`, `is_read` |
| `refresh_tokens` | hashed refresh tokens with expiry and revocation flags |

### Migrations & seed

The schema and seed data are applied together:

```bash
cd backend
node migrations/run.js
```

- `schema.sql` creates all tables (`users`, `items`, `borrow_requests`, `loans`, `reviews`, `conversations`, `messages`, `refresh_tokens`) with indexes. It is idempotent (`CREATE TABLE IF NOT EXISTS`), so running it twice changes nothing.
- `seed.js` inserts 4 users (admin + 3), 4–5 items, finished + pending + active borrows, reviews and chat threads. It is idempotent — skipped if users already exist. The default password for every seeded account is `Password123`.

### Promoting an admin

```sql
UPDATE users SET role = 'admin' WHERE id = <your user id>;
```

### Query safety notes

- Every query in `src/models/*` uses **parameterized placeholders** (`$1, $2, ...`) — values are never concatenated into SQL strings, which protects against SQL injection.
- Search input is passed as a bound parameter (e.g. `'%' || $1 || '%'` combined with `ILIKE`), not string-interpolated.
- Loan creation re-checks `br.status = 'approved'` inside the `INSERT ... SELECT`, so a race between two simultaneous approvals cannot create duplicate loans.

---

## 8. Team

| Role | Responsibility |
|------|----------------|
| **Nabin Dhakal (cpnabin)** — Frontend | UI design (Figma) + Flutter app |
| **Melan Parajuli (MELAN-PARAJULI7)** — Backend | Database + REST APIs |
| **Shulabh Shah (Shulabh-bit)** — Testing & Docs | Testing, report, presentation |

## 9. Project Timeline

- **Start:** November 2026
- **Deadline:** 5 December 2026

## 10. License

This project is developed for academic purposes only.

---

**BorrowCircle** — Making campus sharing simple, safe, and accountable.