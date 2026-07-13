# ADR-001: EarlyEd platform architecture

- Status: Proposed
- Date: 2026-07-13
- Decision owners: EarlyEd Technologies product, engineering, operations

## 1. Context

EarlyEd Technologies needs a production-ready SaaS marketplace that connects:

- childcare professionals and educators
- childcare and early-learning organizations
- internal verification and support teams
- finance and platform administrators

The platform must support credential verification, job and shift matching,
bookings, scheduling, messaging, subscriptions, secure document workflows, and
role-scoped administration.

The supplied Stitch export establishes the initial product direction:

- trust-first landing page
- educator dashboard
- organization dashboard
- admin dashboard
- booking and scheduling workspace
- secure messaging layout
- credential and document center

The repository is currently greenfield, so architectural decisions should favor:

- secure-by-default backend design
- version-controlled infrastructure and business rules
- portability away from WeWeb if needed later
- minimal operational dependence on outside agencies

## 2. Decision summary

EarlyEd should adopt a WeWeb + Supabase architecture with Stripe and managed
communications providers, while keeping business logic centered in PostgreSQL,
RLS policies, SQL functions, and Supabase Edge Functions.

### Frontend

- WeWeb for page composition, responsive layouts, state orchestration, and
  reusable workflows
- role-aware navigation and page composition
- no sensitive authorization logic enforced only in WeWeb visibility rules
- all privileged operations routed through secured tables, RPCs, or Edge
  Functions

### Backend

- Supabase Auth for authentication and session management
- PostgreSQL for normalized relational data, constraints, enums, indexes,
  triggers, and audit events
- PostgreSQL Row-Level Security on every user-sensitive table
- Supabase Edge Functions for:
  - Stripe Checkout and billing portal session creation
  - verified webhook handling
  - secure file upload orchestration
  - notification dispatch
  - privileged admin actions
  - signed document download issuance
- Supabase Realtime for messaging and selected notification updates
- Supabase Storage private buckets for credential documents and messaging
  attachments, or S3 behind a compatible signed access service if storage
  compliance requirements outgrow Supabase Storage

### Observability and operations

- Sentry for frontend and Edge Function exceptions
- PostHog for product analytics and funnel measurement
- provider webhooks and audit tables for email/SMS/billing traceability
- GitHub as the source of truth for migrations, Edge Functions, tests, and
  operating documentation

## 3. Platform ownership model

EarlyEd Technologies must directly own and administer:

- WeWeb workspace and production project
- Supabase organization, projects, and backups
- Stripe account
- email provider account
- SMS provider account
- storage account or bucket ownership
- GitHub repository and deployment pipelines
- domain, DNS, and TLS management
- Sentry and analytics accounts

### Ownership guardrails

- no agency-owned Supabase projects
- no hidden service accounts outside EarlyEd control
- no private WeWeb plugins required to operate the platform
- no secrets stored in browser variables
- no unmanaged cron jobs or webhook relays running outside EarlyEd accounts

## 4. High-level system architecture

```text
WeWeb frontend
  -> Supabase Auth (sign-up, sign-in, session refresh)
  -> PostgREST / RPC / Realtime with RLS
  -> Edge Functions for privileged actions

Supabase PostgreSQL
  -> normalized tables, constraints, RLS, audit logs
  -> functions for conflict-safe booking and admin workflows
  -> optional pg_cron / scheduled jobs for reminders and summaries

Storage
  -> private credential documents
  -> private message attachments
  -> short-lived signed access only after authorization checks

External services
  -> Stripe: subscriptions, invoices, billing portal, webhook events
  -> Email provider: verification, transactional mail, reminders
  -> SMS provider: optional operational alerts and reminders
  -> Sentry: errors and traces
  -> PostHog: analytics
```

## 5. Frontend architecture recommendation

WeWeb should be used as a presentation and workflow orchestration layer, not as
the source of truth for permissions or pricing.

### WeWeb page groups

Based on the supplied UI direction, the initial page inventory should include:

- Marketing
  - Landing page
  - Pricing
  - Terms, privacy, contact
- Shared authenticated
  - Sign in
  - Sign up
  - Password reset
  - Email verification state
  - Suspended/deactivated account page
  - Notification center
  - Account settings
- Professional portal
  - Dashboard
  - Profile editor
  - Credential center
  - Job and shift search
  - Applications
  - Availability and schedule
  - Messages
- Organization portal
  - Dashboard
  - Organization profile
  - Team members and roles
  - Job and shift management
  - Candidate search
  - Bookings and schedule
  - Billing
  - Messages
- Admin and operations portal
  - Platform overview
  - User management
  - Organization management
  - Verification queue
  - Booking oversight
  - Subscription monitoring
  - Audit log explorer
  - Support cases
  - Reports

### WeWeb component system

The Stitch export suggests a consistent shell with:

- responsive sidebar and mobile bottom navigation
- top app bar with search and actions
- dashboard metric cards and bento layouts
- status chips and verification indicators
- data tables with dense admin views
- card-based schedule and messaging modules

Reusable components should be built for:

- auth forms
- dashboard shells
- profile and organization cards
- credential cards
- status badges
- job and shift cards
- schedule calendar blocks
- messaging split-pane layouts
- notification list items
- paginated tables
- confirmation modals
- empty/loading/error states

## 6. Backend architecture recommendation

### Data domains

The backend should be organized around these domains:

1. Identity and access
2. Profiles and organizations
3. Credentials and verification
4. Marketplace search and matching
5. Jobs, shifts, applications, invitations, bookings
6. Availability and scheduling
7. Messaging and attachments
8. Notifications and delivery logs
9. Billing and subscription entitlements
10. Admin operations, audit, exports, and retention

### API pattern

- direct table access only for safe CRUD paths with clear RLS
- RPC functions for transactional workflows such as booking acceptance,
  availability validation, and status transitions
- Edge Functions where server secrets, webhook verification, or external
  providers are involved

## 7. Environment strategy

Maintain separate EarlyEd-owned environments for:

- development
- staging
- production

Each environment should have:

- separate Supabase project
- separate WeWeb environment or project branch
- separate Stripe test/live configuration
- separate email/SMS keys
- separate storage buckets or prefixes
- separate Sentry and analytics environments

### Data residency

- choose the Supabase region based on EarlyEd's primary legal operating
  jurisdiction and customer residency expectations
- keep document storage, backups, analytics destinations, and SMS/email
  providers under the same residency review
- record approved data flows between providers before production launch

### Promotion model

- SQL migrations are version-controlled and applied per environment
- Edge Functions are deployed from GitHub-backed source
- WeWeb configuration changes are promoted only after staging validation
- environment secrets are stored in provider-managed secret stores, never in
  the frontend

## 8. Security architecture principles

- least privilege everywhere
- deny by default through RLS
- server-authoritative role resolution from database membership
- no trust in client-provided role claims beyond authenticated identity
- short-lived signed URLs for private document access
- audit logging for sensitive data access and status changes
- strong database constraints for booking, duplication, and status transitions
- webhook signature verification and idempotency
- suspended accounts lose privileged capabilities immediately

## 9. Portability and vendor-lock-in position

WeWeb is acceptable as the initial frontend because delivery speed matters, but
core business rules must stay outside of WeWeb.

### Logic placement rules

Place in PostgreSQL or Edge Functions:

- permissions
- booking conflict rules
- verification state transitions
- billing state synchronization
- document access checks
- audit logging

Place in WeWeb:

- UI composition
- form orchestration
- optimistic interaction states
- page-level role-aware navigation

This split allows EarlyEd to replace WeWeb later with a custom React or mobile
frontend without rebuilding the business core.

## 10. Recommended implementation order

1. Finalize Phase 0 decisions and open questions.
2. Implement schema, enums, indexes, constraints, and baseline RLS.
3. Add SQL and Edge Function tests for allowed/denied access and booking
   concurrency.
4. Implement credential upload/download flows and reviewer tools.
5. Implement organization, job, shift, application, and booking workflows.
6. Implement messaging, notifications, and subscription billing.
7. Add admin tooling, exports, retention, and reporting.
8. Complete production hardening, runbooks, and knowledge transfer.

## 11. Consequences

### Positive

- strong backend-centric security posture
- clear ownership boundaries
- scalable relational core for marketplace workflows
- replaceable frontend layer
- auditable and testable privileged operations

### Trade-offs

- more upfront schema and policy design work
- additional discipline required to keep WeWeb from accumulating business logic
- more Edge Function and SQL test coverage than a prototype would need

### Risks to manage

- RLS complexity across multi-role organization membership
- scheduling concurrency and race conditions
- reviewer access to sensitive documents
- messaging moderation and legal/privacy boundaries
- subscription entitlement drift if webhooks fail

## 12. Approval checkpoints

Before implementation starts, confirm:

1. final role definitions and admin boundaries
2. public versus private professional profile fields
3. credential taxonomy per region and organization type
4. booking conflict and cancellation business rules
5. storage provider and malware scanning path
6. Stripe plan model and feature gates
7. retention rules for audit, bookings, billing, and documents
