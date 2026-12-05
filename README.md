# BorrowCircle

**A Campus Item Lending Platform — Mobile App + REST API + Admin Dashboard**

BorrowCircle is a full-stack platform where university students lend and borrow academic and project-related items (calculators, textbooks, lab equipment, sports gear) in a structured, trackable, and accountable way — replacing informal WhatsApp-group lending.

The repository contains **three systems** that work together:

| # | System | Folder | Technology | Runs on |
|---|--------|--------|------------|---------|
| 1 | **Mobile App (Frontend)** | `frontend/` | Flutter (Dart) | Android emulator / device (connects to Cloudflare Worker API) |
| 2 | **Backend API** | `backend/` | Cloudflare Workers + D1 (`src/worker.js`) / Node.js + Express + PostgreSQL (`server.js`) | `https://borrow-circle-backend.cpnnabingovnp.workers.dev` (`http://localhost:3000` local) |
| 3 | **Admin Dashboard** | `admin/` | React 19 + Vite (hosted via Cloudflare Workers Static Assets) | `https://borrow-circle-admin.cpnnabingovnp.workers.dev` (`http://localhost:5173` local) |

---

## 1. Project Overview

### The Problem
Students frequently need an item for only a few days but do not want to buy it. Today they rely on WhatsApp groups or personal contacts, which offer **no tracking, no accountability, and no record** of who has what, when it is due, or whether it came back.

### The Solution
BorrowCircle provides a complete lending workflow with proof-of-handover, pricing, receipts, and scoped messaging:

- **Peer-to-Peer lending** (student → student)
- **Peer-to-Group lending** (e.g. IoT Club, Robotics Club — items owned by a club)
- **Full loan workflow:** `Request → Approve → Charges (Deposit / Rent / Insurance) → Handover (QR / OTP) → Return → PDF Receipt & Review`
- **Secure handover** with a one-time 6-digit code / QR code scanner
- **Dashboards** for active loans, overdue items, requests, tasks, and calendar dates

### Key Features

- Registration & login restricted to allowed college email domains
- List items (personal or group-owned) with photos and pricing (`item_value`, `deposit_amount`, `per_day_charge`, `insurance_amount`, `insurance_type`)
- Search, save favourites, and filter available items by keyword / category / condition
- View owner profiles and borrower/lender ratings
- Send borrow requests for specific date ranges with upfront charge quotes
- Approve / reject requests (owner-side, plus admin override)
- Deposit, rental, and insurance payment tracking & deposit refunds on return
- QR code or one-time code for handover confirmation (`mobile_scanner` + `qr_flutter`)
- Return confirmation, overdue detection, and downloadable **return PDF receipts** (available at review time and anytime in loan history)
- Reviews and star ratings after completed loans
- In-app chat with local timezone timestamps:
  - **User ↔ Admin support chats** open anytime (auto-created for newly registered users and directly launchable from the Admin dashboard)
  - **User ↔ User chats** allowed only during active borrow/request windows (`pending`/`approved` request or `active`/`overdue` unreturned loan)
- Biometric / fingerprint login, calendar view of loan dates, notifications, map pickup spot, and legal info screens
- Admin dashboard for users, items, requests, loans, reviews moderation, and support chats

---

## 2. The Three Systems (Detailed)

### 2.1 Frontend — Flutter Mobile App (`frontend/`)

The student-facing mobile application, built with **Flutter** and organised with the **MVVM** (Model–View–ViewModel) pattern and **Provider** state management.

**Architecture:**

```
View (Screen) → ViewModel (ChangeNotifier) → Repository → ApiClient → REST API (Cloudflare Worker / Express)
```

- `lib/main.dart` — composition root: builds the object graph (`ApiClient`, repositories, ViewModels) and runs the app
- `lib/app.dart` — `MaterialApp`, light/dark theme, named routes
- `lib/core/` — constants (API base URL, Google Maps key, colors), `api_client.dart` (HTTP + token refresh), `app_exception.dart`
- `lib/data/` — models and repository/service implementations (`auth`, `item`, `request`, `loan`, `review`, `chat`, `group`)
- `lib/presentation/` — screens, viewmodels, widgets, theme, routes, utils (`Fmt`, validators, PDF/receipt generator)

**Main screens:** splash, welcome/auth, home item feed, all items, saved items, item details, owner profile, make request, add item, deposit & insurance, handover (QR + 6-digit code), QR scanner, return item, review + PDF receipt, reviews list, requests, loans, my listings, groups (choose / join / manage), chat, loan chat, conversation list, contact admin, notifications, calendar, tasks, map, profile, account, legal.

**Main packages** (from `pubspec.yaml`): `http`, `provider`, `shared_preferences`, `image_picker`, `qr_flutter`, `mobile_scanner`, `permission_handler`, `intl`, `local_auth`, `table_calendar`, `add_2_calendar`, `google_maps_flutter`.

**How it talks to the backend:** every network call goes through `lib/core/network/api_client.dart`, which attaches the JWT `Authorization: Bearer <token>`, transparently refreshes an expired token on `401 TOKEN_EXPIRED`, and maps HTTP errors to typed exceptions. The server address is a single constant:

```dart
// lib/core/constants/app_constants.dart
static const String baseUrl = "https://borrow-circle-backend.cpnnabingovnp.workers.dev";
```

| Target | Value to use |
|--------|--------------|
| Deployed Cloudflare API (default) | `https://borrow-circle-backend.cpnnabingovnp.workers.dev` |
| Local Android emulator | `http://10.0.2.2:3000` (`10.0.2.2` = host machine's `localhost`) |
| Local iOS simulator | `http://localhost:3000` |
| Physical device (local backend) | Your computer's LAN IP, e.g. `http://192.168.x.x:3000` |

---

### 2.2 Backend — Cloudflare Worker & Node.js / Express REST API (`backend/`)

The single source of truth for all data, exposed as a REST API with two parity runtimes sharing the same routes and response shapes:

1. **Production (Cloudflare Workers + D1):** `backend/src/worker.js` using Cloudflare D1 (`borrow-circle-db` via `backend/schema.sql` and `backend/wrangler.toml`), deployed at `https://borrow-circle-backend.cpnnabingovnp.workers.dev`.
2. **Local Dev (Express 5 + PostgreSQL):** `backend/server.js` + `backend/src/app.js` executing parameterized queries against PostgreSQL via `pg`.

**Folder layout of `backend/src/`:**

| File / Folder | Responsibility |
|---------------|----------------|
| `worker.js` | Cloudflare Worker router & D1 queries mirroring the Express API |
| `app.js` | Express app setup: middleware, CORS, route mounting |
| `config/` | `config.js` (env access), `db.config.js` (PostgreSQL pool), `multer.config.js` (image uploads), `tokenConfig.js` (token expiry) |
| `routes/` | URL definitions per resource, mounted under `/api/*` in `app.js` |
| `controllers/` | HTTP layer: read `req`, call services, send JSON responses |
| `services/` | business logic, charge calculations, and validation |
| `models/` | all SQL queries (`pool.query`) — the only Express files that touch PostgreSQL |
| `middlewares/` | `auth.middleware.js` (`protect`, `restrictTo`), `error.middleware.js` |
| `utils/` | `appError.js` (typed HTTP errors), `emailValidator.js` (domain allow-list), `pricing.js` |

**API surface:**

| Base path | What it covers |
|-----------|----------------|
| `/api/users` | register (auto-creates admin support chat), login, logout, logout-all, refresh, `me` (get/update profile + avatar), change password |
| `/api/items` | list/search/filter items, `my` listings, get one, create/update/delete (image upload + pricing fields) |
| `/api/requests` | create request, `my` requests, `incoming` requests, get one, charge quote (`/:id/charges`), approve / reject / cancel |
| `/api/loans` | create loan from approved request, `borrowing`, `lending`, get one, `/:id/charges`, `/:id/deposit`, `/:id/insurance`, `/:id/rental`, `/:id/refund-deposit`, handover, return |
| `/api/reviews` | create review, `received`, `given`, `/:id`, reviews of a user (`/user/:id`), reviews of a loan (`/loan/:id`) |
| `/api/chats` | `my` conversations (`can_send`, `type`), start admin/loan/user conversation, get/send messages (borrow-gated for user↔user, always open for admin↔user), mark read |
| `/api/admin` | admin-only: dashboard stats, users (list/detail/role/delete), items, requests (approve/reject), loans, reviews (list/detail/delete), support chats (`GET` & `POST /support-chats`, messages `GET`/`POST`) |
| `/api/health` / `/health` | unauthenticated health check |

**Cross-cutting behaviour:**

- **Auth:** JWT access token (15 min) + refresh token (7 days). Returned both as `httpOnly` cookies (`SameSite=None; Secure` over HTTPS) and in JSON (`access_token`, `refresh_token`), and accepted via cookies or `Authorization: Bearer <token>` (plus body `refresh_token` fallback on `/refresh` and `/logout`). Refresh tokens are stored hashed in `refresh_tokens`.
- **Timestamps:** D1 SQLite `datetime('now')` values in chats are normalized via `toUtcIso` with explicit UTC `Z` suffixes so admin and mobile clients convert accurately to local time.
- **Email rules:** registration checks `ALLOWED_EMAIL_DOMAINS` (`patancollege.edu.np`, `study.beds.ac.uk`, plus standard email validation on the Worker).
- **Uploads:** Express stores uploads locally under `backend/uploads/`; CORS reflects request origin with `Access-Control-Allow-Credentials: true` on the Worker.

---

### 2.3 Admin Dashboard — React Web App (`admin/`)

A browser dashboard for platform admins/moderators, built with **React 19 + Vite 8 + React Router 7**, CSS variables (primary teal `#0F766E`, dark/light theme support, safe-area insets), and `axios`. Deployed on Cloudflare Workers Static Assets at `https://borrow-circle-admin.cpnnabingovnp.workers.dev` via `admin/wrangler.toml` and `admin/.env.production`.

**Auth model:** `POST /api/users/login` authenticates via cookies **and** stores `access_token` / `refresh_token` in `localStorage` (`Authorization: Bearer <token>`), ensuring cross-origin Workers deployments (`borrow-circle-admin` ↔ `borrow-circle-backend`) remain signed in even if third-party cookies are blocked. An axios interceptor refreshes expired tokens once on `401 TOKEN_EXPIRED`. Only accounts with `role = 'admin'` can access `/api/admin/*`.

**Pages:**

| Route | What it does |
|-------|--------------|
| `/login` | Email + password sign-in |
| `/dashboard` | Platform counters + newest users / items / requests / loans / support chats |
| `/users`, `/users/:id` | All accounts: search, role filter; change role, delete (blocked with loan history), view owned items, **open/start support chat** |
| `/items`, `/items/:id` | All listings: search, category / condition / availability filters, delete |
| `/requests`, `/requests/:id` | All requests: status filter, **approve / reject** (admin override) |
| `/loans`, `/loans/:id` | All loans: stage / status filters, deposit/rental/insurance breakdown, handover code visibility |
| `/reviews`, `/reviews/:id` | All reviews: rating filter, detail view, **delete** for moderation |
| `/support-chats`, `/support-chats/:id` | Conversations between users and admins only, with reply composer and local timestamps |

---

## 3. Tech Stack

| Layer | Technology |
|-------|------------|
| Mobile app | Flutter (Dart SDK ^3.13.4), Provider (MVVM) |
| Cloud Backend & Hosting | Cloudflare Workers (`wrangler`), Workers Static Assets |
| Cloud Database | Cloudflare D1 (SQLite) |
| Local Backend API | Node.js, Express 5 |
| Local Database | PostgreSQL (via `pg` connection pool) |
| Auth | JWT (`httpOnly` cookies + `Bearer` tokens) + refresh-token rotation |
| Admin panel | React 19, Vite 8, React Router 7, axios |
| File storage | Local disk (`backend/uploads/`) via Multer (Express) |
| Email | Nodemailer (Gmail OAuth2, Express) |
| Design | Figma |
| Testing | Node test runner (`backend/tests/`), Flutter widget/unit tests (`frontend/test/`), Vite/oxlint (`admin/`) |

---

## 4. System Requirements

### Software

| Component | Requirement |
|-----------|-------------|
| **Node.js** | 18 LTS or newer (backend, admin, Wrangler CLI) |
| **npm** | 9+ (bundled with Node.js) |
| **Wrangler CLI** | `npx wrangler` (for Cloudflare Workers & D1 deployments) |
| **PostgreSQL** | 14 or newer (only needed when running the local Express backend) |
| **Flutter SDK** | 3.13+ / Dart ^3.13.4 (mobile app) |
| **Android Studio** (or VS Code + Flutter extension) | for emulator/device builds |
| **Git** | to clone the repository |

### Hardware (minimum)

- 8 GB RAM (16 GB recommended — Android emulator + Node + browser)
- ~10 GB free disk space (SDKs, `node_modules`, build outputs)
- Internet access for `npm install`, `flutter pub get`, and Cloudflare deploys

### Ports (local development)

| Port | Used by |
|------|---------|
| `3000` | Local Express Backend API (`PORT` in `backend/.env`) |
| `5173` | Local Admin dashboard (Vite dev server; `4173` for `vite preview`) |
| `5432` | Local PostgreSQL |

---

## 5. How to Install & Deploy

### Step 0 — Clone the repository

```bash
git clone https://github.com/Melan-Parajuli7/Borrow-Circle.git
cd Borrow-Circle
```

### Step 1 — Database (Cloudflare D1 or Local PostgreSQL)

#### Option A — Cloudflare D1 (Production)
```bash
cd backend
npx wrangler d1 execute borrow-circle-db --remote --file=schema.sql
```

#### Option B — Local PostgreSQL
1. Install PostgreSQL 14+ and ensure the service is running on port `5432`.
2. Create the database (e.g. `BorrowCircle`) and configure `backend/.env`:

```env
PORT=3000
NODE_ENV=development
DB_HOST=localhost
DB_USER=postgres
DB_PORT=5432
DB_PASSWORD=<your-postgres-password>
DB_NAME=BorrowCircle
ALLOWED_EMAIL_DOMAINS=patancollege.edu.np,study.beds.ac.uk
JWT_ACCESS_SECRET=<random-64-char-string>
JWT_REFRESH_SECRET=<another-random-64-char-string>
```

3. Run all SQL migrations:

```bash
cd backend
npm install
npm run migrate    # runs add_chat_system.sql & add_loan_deposit_insurance.sql
npm start          # starts Express on http://localhost:3000
```

> **Security:** Keep secrets out of commits (never commit `.env`).

### Step 2 — Deploy Backend to Cloudflare Workers

```bash
cd backend
npx wrangler deploy
```

Live API: `https://borrow-circle-backend.cpnnabingovnp.workers.dev` (verify with `/api/health`).

### Step 3 — Admin Dashboard (Local & Cloudflare Deploy)

```bash
cd admin
npm install
npm run dev        # local dev on http://localhost:5173 (copy .env.example -> .env)
```

For production on Cloudflare Workers Static Assets (configured in `admin/.env.production` and `admin/wrangler.toml`):

```bash
cd admin
npm run build      # bundles with VITE_API_URL=https://borrow-circle-backend.cpnnabingovnp.workers.dev/api
npx wrangler deploy
```

Live Admin Dashboard: `https://borrow-circle-admin.cpnnabingovnp.workers.dev`.

Promote an admin user in D1 (or Postgres):

```sql
UPDATE users SET role = 'admin' WHERE id = <your user id>;
```

### Step 4 — Flutter Mobile App

```bash
cd frontend
flutter pub get
flutter run                # pick an Android emulator / connected device
```

Run tests and static checks:

```bash
dart analyze frontend/lib frontend/test
cd frontend && flutter test --no-pub
```

---

## 6. Folder Structure

```
Borrow-Circle-IntialMain/
├── README.md                              ← main project documentation
├── IMPLEMENTATION_SUMMARY.md              ← deposit/insurance, chat, QR notes
├── backend/                               ← SYSTEM 2: Cloudflare Worker + Express API
│   ├── schema.sql                         # Cloudflare D1 SQLite schema + indexes
│   ├── seed.sql, seed2.sql                # D1 seed data
│   ├── wrangler.toml                      # Cloudflare Worker + D1 binding (borrow-circle-db)
│   ├── migrations/
│   │   ├── add_chat_system.sql            # roles, conversations (request_id, admin index), messages
│   │   ├── add_lister_pricing.sql         # lister pricing fields
│   │   ├── add_loan_deposit_insurance.sql # deposit/rental/insurance payment columns
│   │   └── run.js                         # Postgres migration runner
│   ├── src/
│   │   ├── worker.js                      # Cloudflare Worker router & D1 handlers
│   │   ├── app.js                         # Express app: middleware, CORS, route mounting
│   │   ├── config/                        # config.js, db.config.js, multer.config.js, tokenConfig.js
│   │   ├── controllers/                   # user, item, borrowRequests, loan, review, chat, admin
│   │   ├── middlewares/                   # auth (protect, restrictTo), error handler
│   │   ├── models/                        # SQL queries per resource (PostgreSQL)
│   │   ├── routes/                        # Express routes mounted under /api
│   │   ├── services/                      # business logic
│   │   └── utils/                         # AppError, email validation, pricing
│   ├── scripts/                           # cleanup helper scripts
│   ├── tests/                             # Node API / unit / E2E test suites
│   ├── uploads/                           # user-uploaded images (Express)
│   ├── package.json
│   └── server.js                          # local Express entry point
│
├── frontend/                              ← SYSTEM 1: Flutter mobile app (MVVM)
│   ├── lib/
│   │   ├── main.dart                      # dependency injection + runApp
│   │   ├── app.dart                       # MaterialApp, theme, named routes
│   │   ├── core/
│   │   │   ├── constants/                 # app_constants.dart (Cloudflare Worker URL), colors
│   │   │   └── network/                   # api_client.dart, app_exception.dart
│   │   ├── data/
│   │   │   ├── models/                    # user, item, request, loan, charges, review, chat...
│   │   │   ├── repositories/              # API repository implementations
│   │   │   └── services/                  # chat_service.dart
│   │   └── presentation/
│   │       ├── routes/                    # app_routes.dart
│   │       ├── screens/                   # home, items, saved, owner profile, deposit/insurance,
│   │       │                              # handover, qr_scanner, return, review, requests, loans,
│   │       │                              # groups, chat, loan_chat, contact_admin, calendar, map...
│   │       ├── viewmodels/                # ChangeNotifier state holders per feature
│   │       ├── widgets/                   # reusable UI components & bubbles
│   │       ├── theme/                     # app_theme.dart (light & dark)
│   │       └── utils/                     # validators, format.dart (UTC parsing), PDF receipts
│   ├── assets/                            # images & app icon
│   ├── test/                              # Flutter unit & widget tests (109 tests)
│   ├── pubspec.yaml                       # Flutter dependencies
│   ├── API_DOCS.md                        # REST API reference
│   ├── INTEGRATION.md                     # backend integration notes
│   └── README.md                          # frontend-specific docs
│
├── admin/                                 ← SYSTEM 3: React admin dashboard
│   ├── src/
│   │   ├── api/                           # axios.js (cookies + Bearer tokens) & resource APIs
│   │   ├── components/                    # layout/, ui/, forms/
│   │   ├── contexts/                      # AuthContext
│   │   ├── hooks/                         # useApi, useAuth, usePagination
│   │   ├── pages/                         # Dashboard, Login, Users, Items, Requests,
│   │   │                                  # Loans, Reviews, SupportChats
│   │   ├── styles/                        # CSS variables + globals + pages CSS
│   │   ├── utils/                         # format.js (UTC date formatting), helpers
│   │   ├── App.jsx, main.jsx, routes.jsx
│   ├── public/
│   ├── .env.example                       # local dev template (VITE_API_URL)
│   ├── .env.production                    # production Worker API URL
│   ├── wrangler.toml                      # Cloudflare Workers Static Assets config
│   ├── package.json
│   └── vite.config.js
│
└── .git/ , .kilo/                         # tooling folders
```

---

## 7. Database Connection

### Cloudflare D1 (Production)

The Cloudflare Worker (`backend/src/worker.js`) binds directly to Cloudflare D1 via `env.DB` as declared in `backend/wrangler.toml`:

```toml
[[d1_databases]]
binding = "DB"
database_name = "borrow-circle-db"
database_id = "7c3d05c6-503f-48c6-b15d-9e9e94d61abb"
```

Every query uses `.prepare(...).bind(...)` parameterized bindings against SQLite.

### Local PostgreSQL (`backend/src/config/db.config.js`)

For local Express development, `db.config.js` exports a `pg` `Pool` configured from `backend/.env`, and `server.js` calls `connectDB()` **before** `app.listen(...)` so the server exits cleanly if the database is unreachable.

### Tables used by the application

| Table | Purpose |
|-------|---------|
| `users` | accounts: `full_name`, `email`, `password` (SHA-256 on Worker / bcrypt on Express), `role` (`user`/`admin`), `avatar`, timestamps |
| `items` | listings: `title`, `description`, `image_url`, `category`, `condition`, `owner_id`, `is_group_item`, `group_name`, `is_available`, pricing fields (`item_value`, `deposit_amount`, `per_day_charge`, `insurance_amount`, `insurance_type`) |
| `borrow_requests` | `item_id`, `requester_id`, `start_date`, `end_date`, `message`, `status` (`pending` / `approved` / `rejected` / `cancelled`) |
| `loans` | created from approved requests: `request_id`, `item_id`, `borrower_id`, `owner_id`, dates, `handover_code`, `handed_over_at`, `returned_at`, `status` (`active` / `overdue` / `returned`), deposit/rental/insurance payment & refund columns |
| `reviews` | post-return ratings: `loan_id`, `reviewer_id`, `reviewee_id`, `rating`, `comment` |
| `conversations` | chat threads scoped to a loan (`loan_id`), request (`request_id`), item (`item_id`), or admin support (`type = 'admin'`, unique partial index `idx_conversations_admin_unique`) |
| `messages` | chat messages: `conversation_id`, `sender_id`, `text`, `is_read`, `created_at` |
| `refresh_tokens` | hashed refresh tokens with expiry and revocation flags |

### Promoting an admin

```sql
UPDATE users SET role = 'admin' WHERE id = <your user id>;
```

### Query safety notes

- Both the D1 Worker (`prepare().bind(...)`) and Express models (`pool.query(sql, values)`) strictly bind parameters rather than interpolating SQL strings.
- Search filters use bound parameters (`LIKE LOWER(?)` in SQLite, `ILIKE $1` in PostgreSQL).
- Admin support chats are backed by `idx_conversations_admin_unique` so duplicate direct admin threads per user cannot be created.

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
