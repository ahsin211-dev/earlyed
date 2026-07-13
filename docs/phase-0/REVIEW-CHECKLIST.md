# EarlyEd Phase 0 — Review Checklist

Use this checklist when reviewing Phase 0 deliverables before approving Phase 1.

## Planning Documents

- [ ] [01 Architecture Recommendation](01-architecture-recommendation.md) — approved
- [ ] [02 Platform Ownership Model](02-platform-ownership-model.md) — accounts identified
- [ ] [03 Role & Permission Matrix](03-role-permission-matrix.md) — business sign-off on open questions
- [ ] [04 Database ERD](04-database-erd.md) — schema approved
- [ ] [05 RLS Strategy](05-rls-strategy.md) — policy approach approved
- [ ] [06 Booking Conflict Strategy](06-booking-conflict-strategy.md) — approved
- [ ] [07 Secure Document Architecture](07-secure-document-architecture.md) — approved
- [ ] [08 Stripe Architecture](08-stripe-architecture.md) — tiers confirmed
- [ ] [09 Development Milestone Plan](09-development-milestone-plan.md) — phases approved
- [ ] [10 Risk Register](10-risk-and-limitation-register.md) — reviewed

## Technical Proof Points

- [ ] SQL migrations apply cleanly (`supabase db reset`)
- [ ] RLS test suite passes (`tests/rls/rls_tests.sql`)
- [ ] Booking conflict tests pass (`tests/booking/conflict_tests.sql`)
- [ ] Edge Functions compile (`deno check supabase/functions/*/index.ts`)
- [ ] No service-role references in WeWeb-bound config

## Business Decisions Required

- [ ] Primary market jurisdiction (AU assumed)
- [ ] Subscription tier features and pricing
- [ ] Credential retention periods (legal review)
- [ ] Supabase hosting region
- [ ] Email/SMS provider selection
- [ ] Verification workflow (manual vs API)

## Account Provisioning

- [ ] EarlyEd Supabase organization created
- [ ] EarlyEd WeWeb workspace created
- [ ] EarlyEd Stripe account created
- [ ] GitHub repository access configured
- [ ] Domain registered

## UI/UX

- [ ] [Design System](../design/design-system.md) approved
- [ ] [WeWeb Page Inventory](../design/weweb-page-inventory.md) approved
- [ ] Google Stitch screens mapped to build phases

## Sign-off

| Role | Name | Date | Approved |
|------|------|------|----------|
| Product Owner (EarlyEd) | | | |
| Technical Lead | | | |
| Security / Compliance | | | |

**Upon sign-off:** Proceed to Phase 1 — Foundation (Auth, Roles, Profiles, Organizations).
