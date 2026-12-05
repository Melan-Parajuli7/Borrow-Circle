# BorrowCircle Admin

React dashboard for managing BorrowCircle: users, items, borrow requests,
loans, reviews and admin support chats.

Built with **Vite + React 19 + React Router 7**. Styling uses plain CSS with
CSS variables from the Flutter app's palette (primary teal `#0F766E`, light/dark mode support, and safe-area insets).

**Live Admin Dashboard:** https://borrow-circle-admin.cpnnabingovnp.workers.dev  
**Live Backend API:** https://borrow-circle-backend.cpnnabingovnp.workers.dev

## Requirements

- Either the live **Cloudflare Worker API** (configured in `.env.production`) or local Express API (`../backend`) on `http://localhost:3000`
- An account with `role = 'admin'` in the database (see below)

## Getting started (Local)

```bash
npm install
cp .env.example .env   # defaults: VITE_API_URL=http://localhost:3000/api
npm run dev            # http://localhost:5173
```

## Build & Deploy to Cloudflare Workers

```bash
npm run build          # uses .env.production -> https://borrow-circle-backend.cpnnabingovnp.workers.dev/api
npx wrangler deploy    # deploys dist/ using wrangler.toml (SPA static assets)
```

## Configuration

- `.env.example`: local Express API (`VITE_API_URL=http://localhost:3000/api`)
- `.env.production`: production Cloudflare Worker API (`VITE_API_URL=https://borrow-circle-backend.cpnnabingovnp.workers.dev/api`)

## Promoting an admin

The dashboard is only reachable for users whose `role` column is `admin`:

```sql
UPDATE users SET role = 'admin' WHERE id = <your user id>;
```

Regular members who sign in see an "Admins only" screen instead of the
dashboard, and the API answers `403` for every `/api/admin/*` route.

## Pages

| Route | What it does |
|-------|--------------|
| `/login` | Email + password sign-in |
| `/dashboard` | Platform counters + newest users/items/requests/loans/support chats |
| `/users` | All accounts: search, role filter, counters, **Chat** action |
| `/users/:id` | Profile, role change, delete (blocked with loan history), owned items, **Chat with user** |
| `/items` | All listings: search, category/condition/availability filters, delete |
| `/items/:id` | Full item record, delete |
| `/requests` | All requests: status filter, **approve / reject** (admin override) |
| `/requests/:id` | Full request, approve / reject |
| `/loans` | All loans: stage / status filters, deposit/rental/insurance charges |
| `/loans/:id` | Full loan incl. handover code & charges card |
| `/reviews` | All reviews: rating filter, **delete** for moderation |
| `/reviews/:id` | Full review, delete |
| `/support-chats` | Conversations between users and admins only (with local timestamps & user emails) |
| `/support-chats/:id` | Live admin support thread with reply composer |

## How auth works

1. `POST /api/users/login` sets JWT **httpOnly cookies** and returns `access_token` / `refresh_token`.
2. `src/api/axios.js` sends `withCredentials: true` **and** attaches `Authorization: Bearer <token>` from `localStorage`, so cross-origin Cloudflare Workers deployments stay signed in even when third-party cookies are restricted.
3. When the API answers `401` with `code: "TOKEN_EXPIRED"`, the axios interceptor calls `POST /api/users/refresh` (with cookie + `refresh_token`) once and replays the request.
4. If refresh fails, stored tokens are cleared and the UI falls back to the login screen.

Private user-to-user chats are never listed under support chats — only conversations where an admin takes part. Admins can open or reply to any registered user's support chat anytime.
