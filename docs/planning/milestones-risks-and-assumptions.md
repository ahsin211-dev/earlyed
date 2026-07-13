# Milestones, risks, and assumptions

## 1. Delivery milestone plan

This plan follows the requested phased delivery model and keeps secure backend
controls ahead of WeWeb workflow expansion.

### Phase 0: Paid planning and technical validation

Deliverables:

- architecture ADR and ownership model
- role and permission matrix
- initial ERD and table catalog
- RLS strategy and policy matrix
- booking conflict prevention design
- secure document storage and signed access design
- Stripe webhook synchronization design
- risk register and unresolved business rules
- initial recurring cost model
- implementation readiness checklist

Acceptance checklist:

- core roles approved
- public/private data boundaries agreed
- organization membership model agreed
- booking concurrency strategy approved
- secure document flow approved
- Stripe plan and entitlement model approved
- production account ownership plan approved

### Phase 1: Foundation

Scope:

- Supabase project setup across dev, staging, production
- auth and account states
- profiles, organizations, team membership
- credential taxonomy and storage metadata
- baseline RLS and SQL tests
- starter admin dashboard shell

Acceptance checklist:

- sign-up, sign-in, verification, reset, and suspension states work
- users can create and maintain their correct role-scoped base profiles
- org owners can manage members without escalation bugs
- credentials can be uploaded privately and reviewed securely
- RLS automated tests pass for core personas

### Phase 2: Marketplace

Scope:

- professional and opportunity search
- jobs and shifts
- applications and invitations
- availability and scheduling
- booking creation and conflict prevention

Acceptance checklist:

- search is server-filtered and paginated
- duplicate applications are blocked
- overlapping bookings are blocked at the database level
- only authorized organization users can publish jobs or shifts
- availability and booking conflicts are visible and enforceable

### Phase 3: Communication and billing

Scope:

- secure messaging
- notification preferences and delivery flows
- Stripe Checkout, customer portal, and webhook sync
- subscription feature gating

Acceptance checklist:

- messages are visible only to conversation participants
- private attachments use secured access
- notification delivery is logged and retryable
- Stripe events are verified, idempotent, and reflected in PostgreSQL
- org feature access follows verified subscription state

### Phase 4: Administration and production readiness

Scope:

- verification operations
- reporting
- audit logging
- retention, deletion, and export workflows
- monitoring and alerting
- backup and recovery runbooks
- security and performance testing
- knowledge transfer

Acceptance checklist:

- admin permissions are granular and auditable
- export and deletion workflows follow the approved retention matrix
- operational alerts and dashboards are active
- restore procedures are documented and tested
- implementation and admin documentation is complete

## 2. Initial recurring cost model

Exact costs depend on user volume, document storage, message volume, and
notification traffic, but the cost model should be planned around these
categories.

| Service | Cost driver | Planning note |
| --- | --- | --- |
| WeWeb | environment count, seats, app plan | budget for dev/staging/prod workflow, not a single shared project |
| Supabase | project tier, database size, egress, auth volume, function runtime | production should not remain on a hobby tier |
| Storage | document count, average file size, egress | credential documents and message attachments will be a major cost driver |
| Stripe | payment processing fees | separate from platform subscription plan revenue assumptions |
| Email provider | message volume and templates | include verification, reminders, notifications, and support mail |
| SMS provider | message volume and destination geography | use SMS selectively because it scales cost quickly |
| Sentry | event volume and retention | capture frontend and Edge Function errors |
| Analytics | tracked events and retained users | keep event taxonomy disciplined |

## 3. Platform limitations and migration strategy

### WeWeb limitations to plan around

- complex stateful business rules are harder to maintain in frontend workflows
- long-term component versioning can become difficult in large low-code apps
- debugging across visual workflows and backend rules requires discipline

### Supabase considerations

- RLS complexity grows with cross-organization and admin scoping
- realtime should be applied selectively to avoid unnecessary subscription load
- private file security depends on disciplined signed URL handling

### Migration strategy

- keep schema, constraints, and workflows in PostgreSQL and Edge Functions
- document every external integration and secret dependency
- keep page-specific logic thin so a future React, Next.js, or mobile client can
  reuse the same backend

## 4. Risk register

| ID | Risk | Impact | Mitigation |
| --- | --- | --- | --- |
| R1 | RLS policies become inconsistent across org-scoped resources | unauthorized access or blocked legitimate work | use helper functions, policy matrix, and SQL deny/allow tests |
| R2 | Booking race conditions create double-bookings or overfilled shifts | marketplace trust and financial disputes | use row locking, exclusion constraints, idempotency keys, and concurrency tests |
| R3 | Sensitive credential files are exposed through misconfigured storage or URLs | severe privacy and compliance incident | private buckets only, signed URL issuance through server checks, document access audit logs |
| R4 | Stripe webhook failures drift subscription state from reality | incorrect feature access and billing support load | store raw events, enforce signature verification, retry processing, add reconciliation job |
| R5 | Organization members can escalate roles or cross organization boundaries | security breach | organization role changes only through secured workflows with audit logs |
| R6 | Reviewer access is broader than necessary | privacy and compliance risk | scoped reviewer roles, queue assignment, explicit document access checks |
| R7 | Messaging moderation and admin visibility are not legally defined | privacy, trust, and policy risk | define legal and support basis for message oversight before implementation |
| R8 | Retention and deletion rules are unclear for bookings and financial data | legal or operational data loss | approve deletion matrix before destructive workflows are built |
| R9 | Search performance degrades as data volume grows | poor UX and higher query cost | design indexes early and add safe search projections/materialized views |
| R10 | Too much business logic accumulates in WeWeb | difficult maintenance and vendor lock-in | enforce backend-authoritative workflow design reviews |
| R11 | Data residency or cross-border transfer rules are not documented early | compliance, contractual, or procurement blockage | select regions deliberately and document provider data flows before production |

## 5. Assumptions

Current planning assumes:

1. one Supabase project per environment
2. one Stripe customer per organization
3. bookings are organization-owned records linked to individual professionals
4. professionals can control public visibility of approved profile attributes
5. credential approval is required before certain jobs or bookings can be
   accepted
6. organization billing is centralized under the organization owner role unless a
   finance delegate model is later approved
7. admins are not a single unrestricted super-user class; they are scoped by
   role

## 6. Unresolved business rules and questions

These items should be decided before migrations are finalized.

### Identity and role model

1. Can one account act as both professional and organization staff?
2. Can users belong to multiple organizations at once?
3. Are organization owners allowed to transfer ownership themselves, or does an
   admin confirm it?

### Verification and compliance

4. Which credential types are mandatory per role, region, or organization type?
5. What constitutes verification completion for marketplace visibility?
6. Are background checks stored directly or only referenced by verified outcome?

### Marketplace rules

7. Can organizations directly book without an application, or only through
   invitation/acceptance flows?
8. What cancellation windows and penalties apply?
9. Should completed bookings remain conflict-blocking until end time only, or
   until post-shift reconciliation completes?

### Messaging and oversight

10. Which admin roles may join or inspect support and dispute conversations?
11. Are message attachments allowed for all conversations or only support and
    verified participants?

### Billing and entitlements

12. Which features are gated by subscription plan: team size, job posts, search
    depth, messaging volume, reporting, or exports?
13. Do free trials apply to all org types?

### Data retention

14. What are the approved retention periods for credentials, bookings, invoices,
    audit logs, and support cases?
15. What data must remain after account deletion for legal, dispute, or tax
    reasons?

## 7. Recommended next implementation step after review

Once the planning package is approved, the first implementation increment should
deliver:

- initial Supabase SQL migrations for tables, enums, indexes, and helper
  functions
- baseline RLS policies for profiles, organizations, credentials, jobs, and
  bookings
- SQL test harness covering the required personas
- Edge Function stubs for Stripe webhooks and document upload orchestration
