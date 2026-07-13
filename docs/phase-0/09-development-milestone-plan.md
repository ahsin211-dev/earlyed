# Development Milestone Plan

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Overview

Delivery is structured in five phases. **Phase 0** (current) produces planning artifacts and technical proofs. **Phases 1–4** implement production capabilities. Full WeWeb UI build begins after Phase 0 approval.

---

## Phase 0: Paid Planning & Technical Validation ✅ (Current)

**Goal:** De-risk architecture and secure stakeholder alignment.

### Deliverables

| # | Deliverable | Status |
|---|-------------|--------|
| 1 | Architecture recommendation | ✅ |
| 2 | Platform ownership model | ✅ |
| 3 | Role & permission matrix | ✅ |
| 4 | Initial ERD | ✅ |
| 5 | RLS strategy | ✅ |
| 6 | Booking conflict PoC | ✅ SQL |
| 7 | Secure document access PoC | ✅ SQL + Edge stub |
| 8 | Stripe webhook PoC | ✅ Edge stub |
| 9 | Risk register | ✅ |
| 10 | Milestone plan | ✅ |
| 11 | ADR-001 WeWeb + Supabase | ✅ |
| 12 | Cost estimate (indicative) | ✅ |
| 13 | UI/design system from Stitch | ✅ |

### Exit Criteria

- [ ] EarlyEd approves role matrix and ERD
- [ ] Security approach accepted by technical lead
- [ ] Open business rules resolved or documented as assumptions
- [ ] EarlyEd accounts provisioned (Supabase, WeWeb, Stripe test)

---

## Phase 1: Foundation

**Goal:** Auth, identity, org structure, credentials skeleton, core RLS, admin shell.

### Backend

- Supabase Auth: email/password, verification, password reset, magic link
- `profiles`, `user_roles`, `professional_profiles`, `organizations`, `organization_members`
- `credential_types`, `credentials`, `credential_documents` (metadata only)
- RLS foundation + helper functions
- Audit log table + triggers for auth events
- Account status: active, suspended, deactivated
- Terms/privacy consent tracking
- Environment setup: dev, staging, prod projects

### WeWeb

- Auth pages (login, register, reset, verify)
- Role-based onboarding flows
- Professional profile wizard (basic)
- Organization creation + team invite
- Admin shell (user list read-only)
- Design system components from Stitch tokens

### Tests

- RLS tests: anon, professional, org owner, cross-org denied
- Auth flow manual checklist

### Acceptance Checklist

- [ ] User registers, verifies email, completes role onboarding
- [ ] Org owner creates org and invites manager
- [ ] RLS tests pass in CI
- [ ] Suspended user cannot access protected resources
- [ ] No service key in WeWeb export

---

## Phase 2: Marketplace

**Goal:** Search, jobs, shifts, applications, availability, bookings with conflict prevention.

### Backend

- `jobs`, `shifts`, `job_requirements`, `applications`, `invitations`, `bookings`
- `availability_rules`, `availability_exceptions`
- RPC: `search_professionals`, `search_shifts`
- RPC: `confirm_booking` with exclusion constraints
- PostGIS geo queries + indexes
- Saved searches
- Matching engine schema (scores deferred to Phase 2b if needed)

### WeWeb

- Org: job/shift posting, application review
- Professional: opportunity search, apply, availability calendar
- Booking & scheduling UI (from Stitch)
- Search filters with server pagination
- Conflict indicators on calendar

### Tests

- Booking conflict test suite
- Duplicate application constraint tests
- Search pagination performance baseline

### Acceptance Checklist

- [ ] Org publishes shift; professional applies
- [ ] Concurrent confirm — only one succeeds for last slot
- [ ] Overlapping booking rejected at database
- [ ] Search returns paginated results without full table load
- [ ] Unverified professional cannot be booked

---

## Phase 3: Communication & Billing

**Goal:** Messaging, notifications, Stripe subscriptions, feature gating.

### Backend

- `conversations`, `messages`, `message_attachments`
- Realtime subscriptions for messages
- `notifications`, `notification_preferences`, delivery logs
- Edge Functions: email dispatch, optional SMS
- Stripe Checkout, Portal, webhook handler
- `subscriptions`, `stripe_events`, `plan_features`
- Feature gating in RPCs

### WeWeb

- Messaging UI (from Stitch)
- Notification dropdown + preferences
- Org billing page + Stripe redirect flows
- Subscription status display

### Tests

- Webhook idempotency tests
- Message RLS participant tests
- Notification preference respect

### Acceptance Checklist

- [ ] Org subscribes via Stripe Checkout; status syncs via webhook
- [ ] Failed payment triggers notification and past_due state
- [ ] Messages realtime between org and professional
- [ ] Non-participant cannot read conversation

---

## Phase 4: Administration & Production Readiness

**Goal:** Verification workflows, reporting, audit, retention, monitoring, launch.

### Backend

- Verification queue workflows
- Admin reporting materialized views
- Data export and deletion workflows
- Support cases
- Rate limiting on Edge Functions
- Sentry integration
- Backup/restore runbook execution test
- Security penetration test remediation

### WeWeb

- Admin enterprise dashboard (from Stitch)
- Credential review UI for compliance
- Org reporting dashboards
- Data export request UI

### Tests

- Full RLS matrix all personas
- Security test suite (unauthorized API, replay webhook)
- Load test on search and booking paths
- Accessibility audit (WCAG 2.1 AA target)

### Acceptance Checklist

- [ ] Compliance reviewer approves/rejects credential with audit
- [ ] Account deletion workflow completes with retention rules
- [ ] Admin reports load within SLA
- [ ] All documentation complete for knowledge transfer
- [ ] Production go-live checklist signed

---

## WeWeb Page Inventory (from Google Stitch)

| Screen | Role | Phase |
|--------|------|-------|
| Landing / Marketing | Public | 1 |
| Professional Dashboard | R1 | 1–2 |
| Organization Executive Portal | R2–R4 | 2 |
| Admin Enterprise Dashboard | R5–R7 | 1 shell, 4 full |
| Booking & Scheduling | R1, R2–R4 | 2 |
| Secure Messaging | All authenticated | 3 |
| Credential & Document Center | R1, R6 | 1 metadata, 4 review |

See `docs/ui/weweb-page-inventory.md`.

---

## Indicative Recurring Costs (Monthly, AUD)

| Service | Starter Scale | Growth Scale |
|---------|---------------|--------------|
| WeWeb | $85–165 | $165–330 |
| Supabase Pro | $40–75 | $75–150 |
| Stripe | 1.75% + $0.30/txn | Volume-based |
| Resend email | $0–20 | $20–80 |
| Twilio SMS | Usage | Usage |
| Sentry | $0–26 | $26–80 |
| PostHog | $0–50 | $50–150 |
| Storage/bandwidth | $5–20 | $20–100 |

**Note:** Estimates only; depends on MAU, document volume, and message throughput.

---

## Dependencies Between Phases

```mermaid
flowchart LR
    P0[Phase 0 Planning] --> P1[Phase 1 Foundation]
    P1 --> P2[Phase 2 Marketplace]
    P2 --> P3[Phase 3 Comms & Billing]
    P3 --> P4[Phase 4 Production]
```

Phase 3 messaging can start in parallel with late Phase 2 if booking API stable.

---

## Team Responsibilities (Suggested)

| Role | Phases |
|------|--------|
| Supabase/PostgreSQL engineer | All — RLS, migrations, RPCs |
| WeWeb developer | 1–4 — UI components |
| Edge Functions / integrations | 2–4 — Stripe, documents, notifications |
| EarlyEd product owner | 0 — requirements, acceptance |
| EarlyEd compliance | 0, 4 — credential rules, retention |
| QA / security | 1–4 — test execution |

---

## Governance

- Migrations: PR review + RLS tests required
- Production deploy: staging verification + rollback plan
- Weekly demo of completed acceptance criteria
- Phase gate review before next phase start
