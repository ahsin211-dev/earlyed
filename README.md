# EarlyEd Technologies — Workforce Platform

Production-ready childcare and early-education workforce marketplace connecting professionals, educators, organizations, and administrators.

## Stack

| Layer | Technology |
|-------|------------|
| Frontend | WeWeb (responsive desktop, tablet, mobile) |
| Backend | Supabase (PostgreSQL, Auth, RLS, Edge Functions, Realtime, Storage) |
| Billing | Stripe |
| Email | Resend / Postmark / SendGrid |
| SMS | Twilio (optional) |
| Monitoring | Sentry |
| Analytics | PostHog |

## Repository Structure

```
docs/phase-0/          Phase 0 planning deliverables (review before UI build)
docs/design/           Design system and WeWeb page inventory (from Google Stitch)
docs/data-retention/   Deletion and retention matrix
supabase/migrations/   Version-controlled SQL migrations
supabase/functions/    Edge Functions (privileged server-side workflows)
tests/                 RLS, booking conflict, and webhook tests
```

## Phase 0 Status

**Current phase:** Phase 0 — Planning and Technical Validation

Planning deliverables are in [`docs/phase-0/`](docs/phase-0/). **Do not begin full WeWeb UI implementation until these are reviewed and approved.**

| # | Deliverable | Document |
|---|-------------|----------|
| 1 | Architecture recommendation | [01-architecture-recommendation.md](docs/phase-0/01-architecture-recommendation.md) |
| 2 | Platform ownership model | [02-platform-ownership-model.md](docs/phase-0/02-platform-ownership-model.md) |
| 3 | Role and permission matrix | [03-role-permission-matrix.md](docs/phase-0/03-role-permission-matrix.md) |
| 4 | Initial database ERD | [04-database-erd.md](docs/phase-0/04-database-erd.md) |
| 5 | RLS strategy | [05-rls-strategy.md](docs/phase-0/05-rls-strategy.md) |
| 6 | Booking conflict strategy | [06-booking-conflict-strategy.md](docs/phase-0/06-booking-conflict-strategy.md) |
| 7 | Secure document architecture | [07-secure-document-architecture.md](docs/phase-0/07-secure-document-architecture.md) |
| 8 | Stripe architecture | [08-stripe-architecture.md](docs/phase-0/08-stripe-architecture.md) |
| 9 | Development milestone plan | [09-development-milestone-plan.md](docs/phase-0/09-development-milestone-plan.md) |
| 10 | Risk and limitation register | [10-risk-and-limitation-register.md](docs/phase-0/10-risk-and-limitation-register.md) |

## Quick Start (Local Development)

### Prerequisites

- [Supabase CLI](https://supabase.com/docs/guides/cli) v1.200+
- [Docker](https://www.docker.com/) (for local Supabase)
- Node.js 20+ (for Edge Function tests)

### Bootstrap local Supabase

```bash
supabase init   # if not already initialized
supabase start
supabase db reset   # applies migrations + seed
```

### Run RLS tests

```bash
psql "$DATABASE_URL" -f tests/rls/rls_tests.sql
psql "$DATABASE_URL" -f tests/booking/conflict_tests.sql
```

## Environments

| Environment | Purpose | Supabase Project | WeWeb Project |
|-------------|---------|------------------|---------------|
| Development | Local + dev integrations | `earlyed-dev` | `EarlyEd Dev` |
| Staging | UAT, security testing | `earlyed-staging` | `EarlyEd Staging` |
| Production | Live platform | `earlyed-prod` | `EarlyEd Production` |

All accounts (Supabase, Stripe, WeWeb, domain, monitoring) are owned by **EarlyEd Technologies**.

## Security Principles

- **RLS on every user-sensitive table** — never rely on WeWeb visibility rules alone
- **No service-role key in WeWeb** — privileged actions via Edge Functions
- **Stripe state from verified webhooks only** — never trust frontend subscription status
- **Private documents via signed URLs** — never expose storage paths publicly

## License

Proprietary — EarlyEd Technologies. All rights reserved.
