# 9. Development Milestone Plan

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Phase Overview

```mermaid
gantt
    title EarlyEd Delivery Phases
    dateFormat YYYY-MM-DD
    section Phase0
    Planning & POC           :p0, 2026-07-01, 21d
    section Phase1
    Foundation               :p1, after p0, 45d
    section Phase2
    Marketplace              :p2, after p1, 60d
    section Phase3
    Comms & Billing          :p3, after p2, 45d
    section Phase4
    Production Readiness     :p4, after p3, 45d
```

*Timeline is indicative for sequencing only — not calendar commitments.*

## Phase 0: Planning & Technical Validation (Current)

**Goal:** Architecture approval, proof-of-concept validation, no full UI build.

### Deliverables

| Item | Status |
|------|--------|
| Architecture recommendation | ✅ |
| Platform ownership model | ✅ |
| Role and permission matrix | ✅ |
| Initial database ERD | ✅ |
| RLS strategy | ✅ |
| Booking conflict POC (SQL + tests) | ✅ |
| Secure document access POC (Edge Functions) | ✅ |
| Stripe webhook POC (Edge Function + tests) | ✅ |
| Risk register | ✅ |
| Cost estimate | ✅ |
| WeWeb page inventory from Stitch | ✅ |
| Design system tokens | ✅ |

### Exit Criteria

- [ ] EarlyEd stakeholder review and sign-off
- [ ] All open business questions documented with decisions
- [ ] EarlyEd-owned accounts provisioned (dev environment minimum)
- [ ] RLS test suite passes on local Supabase

---

## Phase 1: Foundation

**Goal:** Auth, roles, profiles, organizations, credentials structure, core RLS, base admin.

### Backend

| Task | Priority |
|------|----------|
| Apply migrations 00001–00005 to dev Supabase | P0 |
| Supabase Auth: email/password, verification, reset | P0 |
| Profile and role tables with RLS | P0 |
| Professional profile CRUD | P0 |
| Organization creation and team invites | P0 |
| Organization member roles | P0 |
| Credential types seed data | P0 |
| Credential upload (Edge Function) | P0 |
| Signed URL download (Edge Function) | P0 |
| Account status (suspend/deactivate) | P1 |
| Consent tracking | P1 |
| Base audit logging | P1 |
| Admin user management RPCs | P1 |

### WeWeb

| Page | Stitch Reference |
|------|------------------|
| Landing page | EarlyEd Landing Page (Desktop) |
| Login / Register / Reset | New (auth forms) |
| Professional onboarding | Profile Section |
| Organization onboarding | Organization Dashboard shell |
| Professional dashboard shell | Professional Dashboard (Desktop) |
| Organization dashboard shell | Organization Dashboard (Desktop) |
| Credential center shell | Credential & Document Center |
| Admin shell | Admin Enterprise Dashboard |
| Shared: TopAppBar, NavigationDrawer, BottomNavBar | Stitch shared components |

### Reusable Components (WeWeb)

- Authentication forms
- Role-aware navigation
- Dashboard layout
- Profile cards
- Status badges
- Document upload workflow
- Empty/loading/error states

### Exit Criteria

- [ ] User can register, verify email, log in
- [ ] Professional can complete profile and upload credential
- [ ] Organization owner can create org and invite member
- [ ] RLS tests pass for Phase 1 tables
- [ ] No service keys in WeWeb
- [ ] Dev/staging environments operational

---

## Phase 2: Marketplace

**Goal:** Search, jobs, shifts, applications, invitations, availability, bookings.

### Backend

| Task | Priority |
|------|----------|
| Jobs and shifts CRUD with RLS | P0 |
| Job requirements (credentials/skills) | P0 |
| Search RPCs (professionals, opportunities) | P0 |
| PostGIS geo filtering | P0 |
| Availability rules and exceptions | P0 |
| Applications and invitations | P0 |
| `create_booking_secure()` + Edge Function | P0 |
| Booking conflict tests | P0 |
| Saved searches | P1 |
| Shift status automation | P1 |

### WeWeb

| Page | Stitch Reference |
|------|------------------|
| Job/shift posting forms | Organization Dashboard |
| Professional opportunity search | Professional Dashboard |
| Organization professional search | Organization Dashboard |
| Booking & scheduling | Booking & Scheduling (Desktop) |
| Calendar views | Calendar Section |
| Application management | Organization Dashboard |
| Shift cards, job cards | Bento grids |

### Exit Criteria

- [ ] Organization can publish shift; professional can apply
- [ ] Booking confirmation enforces conflicts at DB level
- [ ] Search is server-side with pagination
- [ ] Calendar shows availability and bookings
- [ ] Concurrent booking test passes

---

## Phase 3: Communication & Billing

**Goal:** Messaging, notifications, Stripe subscriptions.

### Backend

| Task | Priority |
|------|----------|
| Conversations and messages with RLS | P0 |
| Realtime subscriptions for messages | P0 |
| Message attachments (signed URLs) | P1 |
| Notification system (in-app) | P0 |
| Email delivery (Resend) | P0 |
| SMS delivery (Twilio, optional) | P2 |
| Notification preferences | P0 |
| Stripe Checkout + Portal Edge Functions | P0 |
| Stripe webhook handler | P0 |
| Feature gating functions | P0 |
| Subscription sync tests | P0 |

### WeWeb

| Page | Stitch Reference |
|------|------------------|
| Messaging | Verified Messaging (Desktop) |
| Notification dropdown | Dashboard components |
| Billing settings | Organization Dashboard |
| Pricing / upgrade | Landing CTA |

### Exit Criteria

- [ ] Real-time messaging between authorized parties
- [ ] Email notifications for key events
- [ ] Organization can subscribe via Stripe Checkout
- [ ] Webhook syncs subscription status
- [ ] Feature gates block unauthorized features

---

## Phase 4: Administration & Production Readiness

**Goal:** Verification workflows, reporting, audit, retention, monitoring, security testing.

### Backend

| Task | Priority |
|------|----------|
| Verification review workflow | P0 |
| Credential expiry automation | P0 |
| Admin reporting (materialized views) | P1 |
| Deletion request workflow | P0 |
| Data export Edge Function | P0 |
| Malware scanning integration | P1 |
| Sentry integration | P0 |
| PostHog events | P1 |
| Performance indexes review | P1 |
| Backup verification | P0 |

### WeWeb

| Page | Stitch Reference |
|------|------------------|
| Verification queue | Admin Dashboard |
| User management | Admin Dashboard |
| Reporting dashboards | Admin KPI cards |
| Support cases | Admin Dashboard |

### Documentation & KT

- System architecture (updated)
- Admin user guide
- Deployment runbook
- Backup and recovery plan
- Knowledge transfer sessions

### Exit Criteria

- [ ] Compliance reviewer can approve/reject credentials
- [ ] Admin reports show marketplace metrics
- [ ] Account deletion workflow tested
- [ ] Security test checklist complete
- [ ] Production deployment with monitoring
- [ ] Knowledge transfer complete

---

## Acceptance Checklists (Summary)

### Security (All Phases)

- [ ] RLS enabled on all sensitive tables
- [ ] RLS automated tests pass
- [ ] No service role in frontend
- [ ] Stripe webhooks verified and idempotent
- [ ] Document access via signed URLs only
- [ ] Audit logs for sensitive actions

### Performance

- [ ] Search queries < 500ms p95 (10k professionals)
- [ ] Booking creation < 1s p95
- [ ] Message delivery < 2s via Realtime

### Accessibility

- [ ] WCAG 2.1 AA contrast on primary flows
- [ ] Keyboard navigation on forms
- [ ] Screen reader labels on status badges

---

## Recurring Cost Estimate (Indicative)

| Service | Starter Scale (~100 orgs) | Growth Scale (~1000 orgs) |
|---------|---------------------------|---------------------------|
| WeWeb | $155–299/mo (plan dependent) | $299+/mo |
| Supabase Pro | $25/mo + usage | $25–599/mo |
| Stripe | 2.9% + 30¢ per charge | Volume pricing |
| Resend | $0–20/mo | $20–80/mo |
| Twilio SMS | Pay per message | Pay per message |
| Sentry | $0–26/mo | $26–80/mo |
| PostHog | Free tier | $0–450/mo |
| Domain/DNS | ~$15/yr | ~$15/yr |
| **Estimated total** | **~$250–400/mo** | **~$500–1500/mo** |

*Excludes development labour, Stripe transaction fees on revenue, and storage overages.*

## Team Roles (Recommended)

| Role | Responsibility |
|------|----------------|
| Technical lead | Architecture, code review, Supabase |
| WeWeb developer | UI components, workflows, responsive |
| Backend engineer | Migrations, RLS, Edge Functions |
| QA / Security | Test plans, penetration testing |
| Product owner (EarlyEd) | Business rules, acceptance |
| DevOps | CI/CD, environments, monitoring |
