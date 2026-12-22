# Flavours and Fresh

A quick-commerce ordering app for a single neighbourhood grocery store, with generative-AI features. Customers order fruits, vegetables, dairy and packaged food from their phone, the store gets each order in real time, and the store delivers it itself.

It is built to be used every day by a real store, and it is developed by following the software development life cycle (SDLC) step by step, with each phase documented in [`docs/`](docs/).

## Highlights

- **Customer app (PWA):** browse and search the catalog, keep a cart, sign in with Google, save addresses, pay cash on delivery and track order status
- **Store app:** live orders with a sound alert, product and stock management, and store settings
- **Generative AI:** semantic product search, a handwritten shopping list turned into a cart, AI-assisted catalog management, and weekly demand insights
- **Correct by design:** prices are calculated on the server, stock is reserved inside a transaction, and access control is enforced in the database

## Architecture (high level)

```
 Customer PWA ─┐                          ┌─► Web push to store app (order alerts)
               ├──► Supabase (Postgres, ──┤
 Store app  ───┘     Auth, Realtime,      └─► AI service (FastAPI)
                     Storage, Functions)        └─► LLM / embeddings
```

This is a **hybrid** architecture:
- **The core shop runs on Supabase:** the database, authentication, real-time updates and file storage. It has no server to keep alive, so ordering stays reliable.
- **The AI features run in a separate Python FastAPI service.** If that service is down, only the AI features stop. Ordering keeps working.

Full details will be in `docs/02-design.md`.

## Tech stack

| Layer | Technology |
|---|---|
| Frontend | React, TypeScript, Vite, Tailwind CSS, PWA |
| Backend (core) | Supabase: PostgreSQL, Auth (Google sign-in for customers, email and password for admins), Realtime, Storage, Edge Functions |
| Backend (AI) | Python, FastAPI |
| AI | LLM API (free tier), embeddings with pgvector |
| Notifications | Web Push (Service Worker and VAPID) |
| Hosting | Cloudflare Pages (frontend), launching on a free `.pages.dev` address, with `fnfresh.in` planned. The AI service host will be decided in Design. |

## Project roadmap (SDLC)

| # | Phase | Output | Status |
|---|---|---|---|
| 1 | Requirements | [`docs/01-requirements.md`](docs/01-requirements.md) | 🟡 In review |
| 2 | System design | Architecture, ER diagram, API contracts, security model | ⬜ |
| 3 | Project setup | Git, tooling, environments, CI pipeline | ⬜ |
| 4 | Database and auth | Schema, migrations, row-level security, Google sign-in, tests | ⬜ |
| 5 | Customer app | Catalog, cart, checkout, order status and history | ⬜ |
| 6 | Store app | Live orders, catalog management, settings | ⬜ |
| 7 | Notifications | Web push alerts, with reminders for orders not yet accepted | ⬜ |
| 8 | AI service | Smart search, list-to-cart, admin AI helpers, insights | ⬜ |
| 9 | Testing | Unit, integration, end-to-end, user acceptance with the store | ⬜ |
| 10 | Deployment | Hosting, domain, PWA install, monitoring, backups | ⬜ |
| 11 | Maintenance | Bug fixes, feedback, v2 features | ⬜ |

## Repository layout

```
docs/        SDLC documents (requirements, design, test plan, ...)
supabase/    database prototype from an earlier iteration; it will be revisited in phase 2 (design)
```
