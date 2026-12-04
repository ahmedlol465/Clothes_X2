# Clothes_X2 Admin

Standalone admin dashboard (React + TypeScript, Vite). It talks to the NestJS
backend in `../backend` through the admin API (`/api/admin/*`), so the backend
must be running first (see `../RUNNING.md`).

## Setup

```bash
npm install
```

## Run (development)

```bash
npm run dev
```

Opens on <http://localhost:5173>. Sign in with an **admin** account (the same
credentials you would use in the app, for a user with role `admin`).

The API base URL defaults to `http://localhost:3002/api`. To point at another
backend, copy `.env.example` to `.env` and change `VITE_API_BASE_URL`.

CORS: the backend already allows any localhost origin in development, so the
Vite dev server works out of the box.

## Build

```bash
npm run build
```

Outputs static files to `admin/dist/`.

## What it covers

- **Products**: list/search, add, edit, delete (`/admin/products`).
- **Orders**: list with status/store filters, change order status.
- **Customers**: per-customer order totals.
- **Buy list**: what to buy per store with margin.
