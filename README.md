# EarlyEd Technologies — Childcare & Early-Education Workforce Platform

A secure, multi-role SaaS marketplace connecting childcare professionals, educators,
organizations, and administrators. It supports credential verification, job/shift
matching, bookings, scheduling, messaging, subscriptions, document workflows, and
administrative controls.

> **Status:** Phase 0 (Planning & Technical Validation) + Phase 1 foundation backend.
> This repository contains the **backend of record** (PostgreSQL schema, Row-Level
> Security, Edge Functions, tests) and all planning/architecture documentation. The
> WeWeb frontend is built against this backend and is inventoried in
> [`design/weweb-inventory.md`](design/weweb-inventory.md).

## Architecture at a glance

| Layer | Technology | Notes |
|-------|-----------|-------|
| Frontend | WeWeb | Responsive; role-aware navigation; **no authorization logic in the browser** |
| Auth | Supabase Auth | Email/password, magic link, MFA-ready |
| Database | Supabase PostgreSQL | Normalized schema + Row-Level Security on every user-sensitive table |
| Privileged logic | Supabase Edge Functions (Deno) | Stripe webhooks, booking, signed document URLs, admin actions |
| Realtime | Supabase Realtime | Messaging + notifications, gated by RLS |
| Storage | Supabase Storage (private buckets) | Credentials & attachments via short-lived signed URLs |
| Billing | Stripe Billing | Checkout + Customer Portal; state synced only from verified webhooks |
| Email | Resend / Postmark / SendGrid | Transactional email (pluggable provider) |
| SMS | Twilio | Optional notifications |
| Monitoring | Sentry | Frontend + Edge Function error monitoring |
| Analytics | PostHog | Product analytics |

The guiding principle: **all authorization and business rules live in PostgreSQL and
Edge Functions**, so the WeWeb frontend can be replaced later without rebuilding the
backend. See [`docs/01-architecture.md`](docs/01-architecture.md).

## Repository layout

```
docs/                 Planning deliverables (architecture, role matrix, ERD, RLS, Stripe, etc.)
supabase/
  migrations/         Version-controlled SQL migrations (schema, RLS, functions)
  functions/          Edge Functions (Deno / TypeScript)
  tests/              pgTAP-style SQL tests for RLS, constraints, booking conflicts
  seed/               Reference/lookup data seeds
design/               Design system tokens + WeWeb page & component inventory
.github/workflows/    CI (SQL migration apply + tests)
```

## Planning deliverables (Phase 0)

| # | Deliverable | Document |
|---|-------------|----------|
| 1 | Architecture recommendation | [`docs/01-architecture.md`](docs/01-architecture.md) |
| 2 | Platform ownership model | [`docs/02-ownership-model.md`](docs/02-ownership-model.md) |
| 3 | Role & permission matrix | [`docs/03-role-permission-matrix.md`](docs/03-role-permission-matrix.md) |
| 4 | Database ERD | [`docs/04-database-erd.md`](docs/04-database-erd.md) |
| 5 | RLS strategy & policy matrix | [`docs/05-rls-strategy.md`](docs/05-rls-strategy.md) |
| 6 | Booking-conflict strategy | [`docs/06-booking-conflict-strategy.md`](docs/06-booking-conflict-strategy.md) |
| 7 | Secure document architecture | [`docs/07-secure-document-architecture.md`](docs/07-secure-document-architecture.md) |
| 8 | Stripe architecture | [`docs/08-stripe-architecture.md`](docs/08-stripe-architecture.md) |
| 9 | Development milestone plan | [`docs/09-milestone-plan.md`](docs/09-milestone-plan.md) |
| 10 | Risk & limitation register | [`docs/10-risk-register.md`](docs/10-risk-register.md) |
| + | Environment variable inventory | [`docs/11-environment-variables.md`](docs/11-environment-variables.md) |
| + | Data retention & deletion matrix | [`docs/12-data-retention-deletion-matrix.md`](docs/12-data-retention-deletion-matrix.md) |
| + | Testing strategy | [`docs/13-testing-strategy.md`](docs/13-testing-strategy.md) |
| + | Cost & scaling estimate | [`docs/14-cost-and-scaling.md`](docs/14-cost-and-scaling.md) |
| + | Deployment & environments | [`docs/15-deployment.md`](docs/15-deployment.md) |
| + | API, Edge Function & webhook inventory | [`docs/16-api-and-webhook-inventory.md`](docs/16-api-and-webhook-inventory.md) |
| + | Administrator user guide | [`docs/17-admin-user-guide.md`](docs/17-admin-user-guide.md) |
| + | Workflow & business-rule documentation | [`docs/18-workflows-and-business-rules.md`](docs/18-workflows-and-business-rules.md) |
| + | Design system & WeWeb inventory | [`design/design-system.md`](design/design-system.md), [`design/weweb-inventory.md`](design/weweb-inventory.md) |

## Local development

Requires the [Supabase CLI](https://supabase.com/docs/guides/cli) and Docker.

```bash
# start local Supabase (Postgres + Auth + Storage + Edge runtime)
supabase start

# apply all migrations to the local database
supabase db reset          # drops + re-applies migrations + seed

# run the SQL test suite (pgTAP)
supabase test db
```

Copy `.env.example` to `.env` and fill in provider credentials. **No service-role key,
Stripe secret, or provider secret is ever exposed to WeWeb** — those live only in Edge
Function secrets. See [`docs/11-environment-variables.md`](docs/11-environment-variables.md).

## Security posture (summary)

- Row-Level Security enabled on every user-sensitive table; deny-by-default.
- Privileged writes (bookings, role changes, verification decisions, billing) go through
  Edge Functions with server-side validation and audit logging.
- Private storage buckets; documents served only via short-lived signed URLs after an
  authorization check.
- Stripe webhooks verified by signature, processed idempotently, deduplicated by event id.
- Booking conflicts prevented at the database level with exclusion constraints,
  transactions, and row locking — never in the frontend.
- Immutable, append-only audit log; users cannot modify or delete their own entries.

Full detail in [`docs/13-testing-strategy.md`](docs/13-testing-strategy.md) (security tests)
and [`docs/05-rls-strategy.md`](docs/05-rls-strategy.md).
