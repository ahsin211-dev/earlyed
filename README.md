# EarlyEd Technologies — Workforce Platform

Production-ready childcare and early-education workforce SaaS connecting professionals, organizations, and administrators through credential verification, job/shift matching, bookings, messaging, and subscriptions.

## Architecture

| Layer | Technology |
|-------|------------|
| Frontend | WeWeb (responsive, role-aware) |
| Backend | Supabase (PostgreSQL, Auth, RLS, Edge Functions, Realtime, Storage) |
| Billing | Stripe |
| Email | Resend / Postmark / SendGrid |
| SMS | Twilio (optional) |
| Monitoring | Sentry |
| Analytics | PostHog |

**Security principle:** Authorization is enforced in PostgreSQL RLS, database constraints, and Edge Functions — never only in WeWeb visibility rules.

## Repository Structure

```
docs/
  phase-0/          # Planning deliverables (review before UI build)
  ui/               # Design system and WeWeb inventory from Google Stitch
supabase/
  migrations/       # Version-controlled SQL schema
  tests/            # RLS and constraint tests
  functions/        # Edge Functions (webhooks, privileged workflows)
```

## Phase 0 Status

This repository currently contains **Phase 0: Paid Planning and Technical Validation** deliverables:

1. [Architecture Recommendation](docs/phase-0/01-architecture-recommendation.md)
2. [Platform Ownership Model](docs/phase-0/02-platform-ownership-model.md)
3. [Role & Permission Matrix](docs/phase-0/03-role-permission-matrix.md)
4. [Database ERD](docs/phase-0/04-database-erd.md)
5. [RLS Strategy](docs/phase-0/05-rls-strategy.md)
6. [Booking Conflict Strategy](docs/phase-0/06-booking-conflict-strategy.md)
7. [Secure Document Architecture](docs/phase-0/07-secure-document-architecture.md)
8. [Stripe Architecture](docs/phase-0/08-stripe-architecture.md)
9. [Development Milestone Plan](docs/phase-0/09-development-milestone-plan.md)
10. [Risk & Limitation Register](docs/phase-0/10-risk-and-limitation-register.md)

Additional: [ADR-001 WeWeb + Supabase](docs/phase-0/adr-001-weweb-supabase-architecture.md), [Testing Strategy](docs/testing-strategy.md), [Data Retention Matrix](docs/data-retention-deletion-matrix.md)

## Proof of Concepts

| PoC | Location |
|-----|----------|
| Booking conflict prevention | `supabase/migrations/20260713000002_booking_conflict_poc.sql` |
| Secure document access | `supabase/migrations/20260713000003_document_access_poc.sql` |
| Stripe webhook idempotency | `supabase/functions/stripe-webhook/` |
| RLS role simulation tests | `supabase/tests/rls/` |

## Environments

| Environment | Purpose |
|-------------|---------|
| `development` | Local Supabase + WeWeb preview |
| `staging` | Pre-production integration testing |
| `production` | Live EarlyEd platform |

Each environment uses separate Supabase projects, Stripe accounts (test/live), and credential stores owned by EarlyEd Technologies.

## Next Steps

1. Review Phase 0 deliverables with EarlyEd stakeholders
2. Confirm unresolved business rules (see Risk Register)
3. Approve role matrix and ERD
4. Begin Phase 1: Foundation (auth, roles, profiles, core RLS)

## Ownership

All platform accounts, credentials, and infrastructure must be owned by **EarlyEd Technologies**. See [Platform Ownership Model](docs/phase-0/02-platform-ownership-model.md).
