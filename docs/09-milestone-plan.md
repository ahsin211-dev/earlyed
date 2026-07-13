# 09 — Development Milestone Plan

Effort is described in terms of scope and dependencies, not calendar time. Each milestone
ends with an acceptance checklist and passing automated tests.

## Phase 0 — Planning & Technical Validation (this deliverable)
- Architecture decision record ✅ ([01](01-architecture.md))
- Confirmed WeWeb + Supabase architecture ✅
- Role & permission matrix ✅ ([03](03-role-permission-matrix.md))
- Initial ERD ✅ ([04](04-database-erd.md))
- RLS strategy ✅ ([05](05-rls-strategy.md))
- Booking-conflict PoC ✅ ([06](06-booking-conflict-strategy.md) + migration + test)
- Secure document-access PoC ✅ ([07](07-secure-document-architecture.md) + Edge Function)
- Stripe webhook PoC ✅ ([08](08-stripe-architecture.md) + Edge Function + test)
- Risk register ✅ ([10](10-risk-register.md))
- Cost estimate ✅ ([14](14-cost-and-scaling.md))
- Platform limitations & migration strategy ✅ ([14](14-cost-and-scaling.md))

**Acceptance:** planning docs reviewed & approved by EarlyEd; migrations apply cleanly;
PoC tests pass.

## Phase 1 — Foundation
Scope: authentication, platform + org roles, professional & organization profiles, team
members, credential structure, core RLS, base admin dashboard, dev/staging/prod setup.

Backend components: `profiles`, `user_roles`, `consent_records`, `professional_profiles`,
`organizations`, `organization_members`, `organization_locations`, `credential_types`,
`credentials`, `credential_documents`, `verification_reviews`; RLS + helpers; audit log
infra; `document-signed-url` and `admin-user-action` Edge Functions.

**Acceptance:** all persona RLS tests pass; onboarding by role works; admin can view/
suspend users; three environments provisioned.

## Phase 2 — Marketplace
Scope: search & matching, jobs, shifts, applications, invitations, availability, bookings,
conflict prevention.

Backend: `jobs`, `shifts`, `job_requirements`, `applications`, `invitations`, `bookings`,
`availability_rules`, `availability_exceptions`; `search_jobs`/`search_professionals`
RPCs; `app.accept_booking`; `booking-accept` Edge Function; matching-engine scaffolding.

**Acceptance:** booking-conflict tests pass; server-side paginated/indexed search;
duplicate/overlap/race prevention verified.

## Phase 3 — Communication & Billing
Scope: messaging, notifications, Stripe subscriptions, customer portal, webhooks, feature
gating.

Backend: `conversations`, `conversation_members`, `messages`, `message_attachments`,
`notifications`, `notification_preferences`, `notification_deliveries`, `subscriptions`,
`stripe_events`; Edge Functions `stripe-webhook`, `create-checkout-session`,
`create-billing-portal`, `notifications-dispatch`; Realtime config.

**Acceptance:** replayed-webhook test passes; entitlement gating enforced server-side;
messaging RLS verified; notification delivery logged & retried.

## Phase 4 — Administration & Production Readiness
Scope: verification workflows, reporting, audit logging completeness, retention/deletion,
data export, monitoring, backups, security & performance testing, documentation, KT.

Backend: `deletion_requests`, `data_exports`, `reports`, `support_cases`; scheduled report
jobs / materialized views; Sentry + PostHog wiring; backup/restore runbook.

**Acceptance:** full security test suite passes; deletion matrix implemented; reports
accurate; monitoring & backups verified; docs & KT delivered.

## Milestone acceptance checklist template
- [ ] Migrations apply on a clean database and are reversible/forward-only per policy.
- [ ] RLS tests (all personas, allow + deny) pass.
- [ ] Constraint & booking-conflict tests pass.
- [ ] Edge Function tests pass; secrets absent from client.
- [ ] Manual role-based journeys verified on staging.
- [ ] Accessibility + responsive checks on affected screens.
- [ ] Docs updated (component inventory, API/webhook inventory, env vars).
