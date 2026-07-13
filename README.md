# EarlyEd Technologies — Platform Repository

Childcare and early-education workforce platform connecting professionals, organisations, and administrators through a secure, multi-role SaaS marketplace.

---

## Repository Structure

```
/
├── docs/                          # Architecture and planning documentation
│   ├── 00-architecture-recommendation.md
│   ├── 01-platform-ownership-model.md
│   ├── 02-role-permission-matrix.md
│   ├── 03-database-erd.md
│   ├── 04-rls-strategy.md
│   ├── 05-booking-conflict-strategy.md
│   ├── 06-secure-document-architecture.md
│   ├── 07-stripe-architecture.md
│   ├── 08-milestone-plan.md
│   ├── 09-risk-register.md
│   ├── 10-weweb-component-inventory.md
│   ├── 11-deletion-matrix.md
│   ├── 12-cost-estimates.md
│   └── 13-testing-strategy.md
│
├── supabase/
│   ├── config.toml                # Local Supabase CLI configuration
│   ├── migrations/                # Versioned SQL migrations (run in order)
│   │   ├── 001_extensions_and_types.sql
│   │   ├── 002_core_tables.sql
│   │   ├── 003_professional_and_organisations.sql
│   │   ├── 004_credentials.sql
│   │   ├── 005_jobs_and_shifts.sql
│   │   ├── 006_bookings_and_availability.sql
│   │   ├── 007_messaging_and_notifications.sql
│   │   ├── 008_billing_and_admin.sql
│   │   └── 009_rls_policies.sql
│   ├── functions/                 # Supabase Edge Functions (Deno/TypeScript)
│   │   ├── book-shift/            # Atomic booking with conflict prevention
│   │   ├── generate-signed-url/   # Secure credential document access
│   │   ├── stripe-webhook/        # Verified Stripe event processing
│   │   ├── verify-credential/     # Credential review by compliance reviewer
│   │   └── send-notification/     # Email and SMS delivery
│   └── tests/
│       ├── rls_tests.sql          # RLS policy test scenarios
│       └── constraint_tests.sql   # Database constraint tests
│
├── weweb/                         # WeWeb-specific configuration and notes
│
├── .env.example                   # Environment variable inventory (no secrets)
└── README.md
```

---

## Phase 0 Deliverables

This repository contains the complete Phase 0 planning and technical validation deliverables:

| Deliverable | Location |
|---|---|
| Architecture Recommendation | `docs/00-architecture-recommendation.md` |
| Platform Ownership Model | `docs/01-platform-ownership-model.md` |
| Role and Permission Matrix | `docs/02-role-permission-matrix.md` |
| Database ERD | `docs/03-database-erd.md` |
| RLS Strategy | `docs/04-rls-strategy.md` |
| Booking Conflict Strategy | `docs/05-booking-conflict-strategy.md` |
| Secure Document Architecture | `docs/06-secure-document-architecture.md` |
| Stripe Architecture | `docs/07-stripe-architecture.md` |
| Development Milestone Plan | `docs/08-milestone-plan.md` |
| Risk and Limitation Register | `docs/09-risk-register.md` |
| WeWeb Component Inventory and UI/UX | `docs/10-weweb-component-inventory.md` |
| Data Deletion Matrix | `docs/11-deletion-matrix.md` |
| Recurring Cost Estimates | `docs/12-cost-estimates.md` |
| Testing Strategy | `docs/13-testing-strategy.md` |

SQL migrations and Edge Functions are provided as implementation-ready code for Phase 1.

---

## Technology Stack

| Layer | Technology |
|---|---|
| Frontend | WeWeb |
| Auth | Supabase Auth |
| Database | PostgreSQL 15+ (Supabase) |
| Backend Functions | Supabase Edge Functions (Deno/TypeScript) |
| File Storage | Supabase Storage (private buckets) |
| Realtime | Supabase Realtime (RLS-protected) |
| Billing | Stripe Subscriptions |
| Email | Resend |
| SMS | Twilio (feature-flagged) |
| Error Monitoring | Sentry |
| Analytics | PostHog |

---

## Quick Start — Local Development

### Prerequisites

- [Supabase CLI](https://supabase.com/docs/guides/local-development)
- [Deno](https://deno.land/) (for Edge Functions)
- [Node.js 18+](https://nodejs.org/) (optional, for tooling)

### Setup

```bash
# 1. Clone the repository
git clone https://github.com/earlyed-technologies/platform.git
cd platform

# 2. Copy environment variables
cp .env.example .env.local
# Edit .env.local with your development credentials

# 3. Start local Supabase
supabase start

# 4. Run migrations
supabase db reset

# 5. Serve Edge Functions locally
supabase functions serve

# 6. (Optional) Test with Stripe CLI
stripe listen --forward-to http://localhost:54321/functions/v1/stripe-webhook
```

### Running Tests

```bash
# Database tests (requires local Supabase running)
psql postgresql://postgres:postgres@localhost:54322/postgres -f supabase/tests/rls_tests.sql
psql postgresql://postgres:postgres@localhost:54322/postgres -f supabase/tests/constraint_tests.sql

# Edge Function tests (requires Deno)
deno test supabase/functions/book-shift/
```

---

## Migration Execution Order

Migrations must be run in numerical order. Each migration is idempotent where possible.

```bash
# Apply all migrations (Supabase CLI handles ordering automatically)
supabase db push

# Or manually in order:
# 001 → 002 → 003 → 004 → 005 → 006 → 007 → 008 → 009
```

---

## Deployment

### Supabase Edge Functions

```bash
# Deploy all functions
supabase functions deploy

# Deploy individual function
supabase functions deploy book-shift
supabase functions deploy stripe-webhook

# Set secrets (do this before deploying to production)
supabase secrets set STRIPE_SECRET_KEY=sk_live_...
supabase secrets set STRIPE_WEBHOOK_SECRET=whsec_...
supabase secrets set RESEND_API_KEY=re_...
```

### Stripe Webhook Registration

Register the webhook endpoint in Stripe Dashboard:
- **Endpoint URL:** `https://your-project-ref.supabase.co/functions/v1/stripe-webhook`
- **Events to listen for:** See `docs/07-stripe-architecture.md`

---

## Security Notes

- The **service-role key** must NEVER appear in WeWeb project variables or any browser-accessible configuration.
- The **anon key** is safe for WeWeb — it is subject to RLS policies.
- All **credential documents** are stored in private buckets. Access requires the `generate-signed-url` Edge Function.
- All **Stripe webhook events** must be verified before processing. The `stripe-webhook` function validates the `Stripe-Signature` header on every request.
- **Booking conflicts** are prevented by a PostgreSQL exclusion constraint on `bookings` (the `no_overlapping_confirmed_bookings` constraint). This is the final safety net — it cannot be bypassed by the application layer.
- **Audit logs** are append-only via RLS policies. Even platform administrators cannot delete audit log entries.

---

## Unresolved Business Rules

Before Phase 1 build begins, the following questions must be answered by EarlyEd Technologies:

See `docs/09-risk-register.md` — section "Unresolved Business Rules" for the full list.

Key items:
- Is there a marketplace commission? (affects Stripe Connect vs Billing)
- What are the legal retention periods for Australian childcare records?
- Is background check integration (e.g. LEAP, CV Check) required in Phase 1?
- What is the cancellation penalty policy?
- What is the data residency requirement?

---

## Platform Ownership

EarlyEd Technologies must own all service accounts. See `docs/01-platform-ownership-model.md` for the complete ownership matrix and credential rotation policy.

---

## Contact and Handover

For knowledge transfer and onboarding, refer to `docs/08-milestone-plan.md` — Phase 4, section "Documentation and Knowledge Transfer".

All runbooks, admin guides, and deployment documentation are to be delivered at Phase 4 completion.
