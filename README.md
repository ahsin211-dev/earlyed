# EarlyEd Technologies — Workforce Platform

Production-ready childcare and early-education workforce marketplace connecting professionals, educators, organizations, and administrators.

## Documentation

| Guide | Description |
|-------|-------------|
| **[Getting started](docs/GETTING-STARTED.md)** | How to run the app locally (Supabase, Edge Functions, WeWeb) |
| **[Architecture index](docs/architecture/README.md)** | System design, security model, module map, doc links |
| **[Code structure](docs/CODE-STRUCTURE.md)** | Repository layout, conventions, where to add code |
| **[Supabase backend](supabase/README.md)** | Migrations, functions, local commands |
| **[Phase 0 planning](docs/phase-0/REVIEW-CHECKLIST.md)** | Planning deliverables and review checklist |
| **[Tests](tests/README.md)** | RLS and booking conflict test suites |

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

## Quick start

```bash
git clone https://github.com/ahsin211-dev/earlyed.git
cd earlyed
cp .env.example .env

# Start local Supabase (requires Docker)
supabase start
supabase db reset

# Run tests
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -f tests/rls/rls_tests.sql

# Serve Edge Functions
supabase functions serve --env-file supabase/.env.local
```

Full instructions: **[docs/GETTING-STARTED.md](docs/GETTING-STARTED.md)**

## Repository structure

```
earlyed/
├── docs/
│   ├── GETTING-STARTED.md       # How to run the app
│   ├── CODE-STRUCTURE.md        # Code layout and conventions
│   ├── architecture/README.md   # Architecture documentation index
│   ├── phase-0/                 # Planning deliverables
│   ├── design/                  # Design system and WeWeb inventory
│   └── data-retention/          # Deletion matrix
├── supabase/
│   ├── migrations/              # Version-controlled SQL schema
│   ├── functions/               # Edge Functions (Deno)
│   └── seed.sql                 # Dev seed data
├── tests/                       # RLS and business rule tests
└── .github/workflows/           # CI
```

WeWeb UI pages live in **EarlyEd's WeWeb workspace** (not in this repo). See [Getting started § Connect WeWeb](docs/GETTING-STARTED.md#6-connect-weweb-frontend).

## Phase 0 status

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

## Environments

| Environment | Purpose | Supabase Project | WeWeb Project |
|-------------|---------|------------------|---------------|
| Development | Local + dev integrations | `earlyed-dev` | `EarlyEd Dev` |
| Staging | UAT, security testing | `earlyed-staging` | `EarlyEd Staging` |
| Production | Live platform | `earlyed-prod` | `EarlyEd Production` |

All accounts (Supabase, Stripe, WeWeb, domain, monitoring) are owned by **EarlyEd Technologies**.

## Security principles

- **RLS on every user-sensitive table** — never rely on WeWeb visibility rules alone
- **No service-role key in WeWeb** — privileged actions via Edge Functions
- **Stripe state from verified webhooks only** — never trust frontend subscription status
- **Private documents via signed URLs** — never expose storage paths publicly

## License

Proprietary — EarlyEd Technologies. All rights reserved.
