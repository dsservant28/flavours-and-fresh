# Flavours and Fresh: instructions for Claude

Flavours and Fresh is a quick-commerce ordering app for one physical grocery store, which sells fruits, vegetables, dairy and packaged, licensed food (under 500 products). The store delivers the orders itself. Jay uses it every day for the real business, and it is also a **resume project**, so it must follow textbook SDLC practice and include generative-AI features.

The project overview and roadmap are in `README.md`. The phase documents are in `docs/`. The requirements are in `docs/01-requirements.md`, and that file is the source of truth for scope.

## How to work with Jay

- Jay is a developer (React, Python, PostgreSQL) who wants to **understand and be able to explain every decision in an interview**. Explain the reasoning behind each step, including the alternatives considered and the trade-offs.
- Work **one SDLC phase or step at a time**. Check in and get agreement before starting the next one. Don't jump ahead into implementation.
- Each phase produces a document in `docs/`, and the roadmap table in `README.md` is updated when a phase changes status.

## Decisions made (2026-12-22)

- **Customer login:** name, mobile number and an SMS OTP. Customers have accounts with saved addresses and order history.
- **Payment:** COD only in v1. No payment gateway.
- **Architecture: hybrid.** The core shop runs on Supabase (Postgres, Auth, Realtime, Storage, Edge Functions). AI features live in a separate **Python FastAPI** service, and ordering must keep working when that service is down.
- **AI features, all in scope:** smart (semantic) search, shopping list or photo to cart, admin helpers (descriptions, category suggestions, bill photo to catalog) and weekly demand insights.
- **Frontend:** React, TypeScript, Vite and Tailwind, delivered as a PWA. Notifications go through a Telegram bot.

## Hard rules (carry into design)

- Prices and totals are calculated on the server and never trusted from the client.
- Database-level access control (RLS) everywhere.
- Money is stored as integer paise.
- No secrets in frontend code.
- AI output is always confirmed by a person, is grounded in the real catalog, and no customer personal data is sent to AI providers.
- Keep running cost near ₹0. The expected costs are the domain and SMS OTP.

## Existing code

`supabase/` holds a database prototype from an earlier iteration, built for the old design where customers had no accounts. Don't build on it blindly. It will be reviewed and reworked in the design phase.
