# Development Milestone Plan — EarlyEd Technologies

## Phase 0: Paid Planning and Technical Validation

**Deliverables (this document set)**

| Deliverable | Status |
|---|---|
| Architecture recommendation | Complete |
| Platform ownership model | Complete |
| Role and permission matrix | Complete |
| Initial ERD | Complete |
| RLS strategy | Complete |
| Booking-conflict strategy | Complete |
| Secure document architecture | Complete |
| Stripe architecture | Complete |
| Risk register | Complete |
| Cost estimates | Complete |
| Deletion matrix | Complete |
| WeWeb component inventory | Complete |
| Testing strategy | Complete |

**Technical validation tasks before Phase 1 begins:**

- [ ] EarlyEd creates Supabase organisation and three projects (dev/staging/prod)
- [ ] EarlyEd creates GitHub organisation and repository; grants developer access
- [ ] EarlyEd creates Stripe account; creates test products and prices
- [ ] EarlyEd creates Resend account; verifies domain
- [ ] Stripe webhook proof of concept (verified signature, idempotency) — tested in dev
- [ ] Booking conflict proof of concept (exclusion constraint + stored proc) — tested in dev
- [ ] Signed URL proof of concept (private bucket → time-limited URL) — tested in dev
- [ ] WeWeb connection to Supabase anon key confirmed
- [ ] JWT custom claims hook configured and tested

---

## Phase 1: Foundation

**Goal:** Authenticated, role-based platform with profiles, organisations, and core infrastructure.

### 1.1 Infrastructure Setup

- [ ] Supabase dev/staging/prod projects configured
- [ ] Environment variables documented and injected via Supabase Secrets
- [ ] GitHub repository with migrations, Edge Functions, and CI configuration
- [ ] `supabase/migrations/` folder with numbered SQL migration files
- [ ] Supabase CLI configured for local development
- [ ] Pre-commit hooks for SQL linting

### 1.2 Database Foundation (migrations 001–004)

- [ ] Extensions and types
- [ ] `profiles`, `user_roles` tables with RLS
- [ ] `professional_profiles` and related tables with RLS
- [ ] `organisations`, `organisation_members`, `organisation_locations` with RLS
- [ ] Auth helper functions (`auth.has_role`, `auth.is_org_member`, etc.)
- [ ] JWT custom claims hook
- [ ] Audit log table and trigger

### 1.3 Authentication Module

- [ ] Email/password registration
- [ ] Email verification flow
- [ ] Password reset
- [ ] Login / logout
- [ ] Magic-link login
- [ ] Session expiry handling
- [ ] Suspended/deactivated account states
- [ ] Terms and privacy consent tracking
- [ ] Rate limiting on auth endpoints (Supabase built-in + Edge Fn)

### 1.4 Onboarding

- [ ] Professional onboarding flow (profile creation, role assignment)
- [ ] Organisation onboarding flow (org creation, subscription initiation)
- [ ] Role-based redirect after login

### 1.5 WeWeb Pages and Components — Phase 1

- [ ] Login page
- [ ] Register page (professional / organisation choice)
- [ ] Email verification page
- [ ] Password reset page
- [ ] Professional onboarding wizard
- [ ] Organisation onboarding wizard
- [ ] Professional dashboard (shell)
- [ ] Organisation dashboard (shell)
- [ ] Admin dashboard (shell)
- [ ] Role-aware navigation component
- [ ] Profile edit page (professional)
- [ ] Organisation profile edit page

### 1.6 Credential Structure

- [ ] `credential_types` seeded with standard Australian childcare requirements
- [ ] `credentials` and `credential_documents` tables with RLS
- [ ] Document upload flow (authorize-upload → signed upload URL → confirm)
- [ ] Credential status display
- [ ] Basic compliance reviewer queue

### 1.7 Base Admin Dashboard

- [ ] User list with status and role
- [ ] Organisation list
- [ ] Credential review queue
- [ ] Role management
- [ ] Account suspension

---

## Phase 2: Marketplace

**Goal:** Search, matching, jobs, shifts, applications, bookings, and availability.

### 2.1 Database (migrations 005–008)

- [ ] `jobs`, `shifts`, `job_requirements` tables with RLS
- [ ] `applications`, `invitations` tables with RLS
- [ ] `bookings` table with exclusion constraint and stored procedure
- [ ] `availability_rules`, `availability_exceptions` tables with RLS
- [ ] `saved_searches` table
- [ ] PostGIS extension and location indexes

### 2.2 Search and Matching

- [ ] Server-side professional search with filters (Edge Fn or RPC)
- [ ] Server-side job/shift search with filters
- [ ] Pagination (cursor-based)
- [ ] Saved searches
- [ ] Search result counts

### 2.3 Jobs and Shifts

- [ ] Job creation wizard (org users)
- [ ] Shift creation within jobs
- [ ] Job status management (draft → published → paused → filled → completed)
- [ ] Job requirement configuration (credentials, skills)
- [ ] Job listing pages (search results, org dashboard)

### 2.4 Applications and Invitations

- [ ] Professional applies to job/shift
- [ ] Organisation reviews applications
- [ ] Accept / reject application
- [ ] Organisation invites professional
- [ ] Professional accepts / declines invitation
- [ ] Duplicate application prevention

### 2.5 Bookings

- [ ] `book-shift` Edge Function with stored procedure
- [ ] Booking confirmation modal
- [ ] Booking cancellation
- [ ] Booking status transitions (complete, no-show)
- [ ] Booking history pages
- [ ] Conflict detection UI feedback

### 2.6 Availability and Scheduling

- [ ] Weekly availability configuration
- [ ] Date-specific exceptions
- [ ] Calendar views (day, week, month)
- [ ] Organisation schedule view
- [ ] Availability filtering in search
- [ ] UTC storage with local timezone display

### 2.7 WeWeb Pages — Phase 2

- [ ] Professional search page (organisation view)
- [ ] Job/shift search page (professional view)
- [ ] Job detail page
- [ ] Shift detail page
- [ ] Application list (professional)
- [ ] Application management (organisation)
- [ ] Booking list (professional)
- [ ] Booking management (organisation)
- [ ] Availability calendar (professional)
- [ ] Organisation scheduling calendar

---

## Phase 3: Communication and Billing

**Goal:** Messaging, notifications, Stripe subscriptions, and feature gating.

### 3.1 Messaging

- [ ] `conversations`, `conversation_members`, `messages`, `message_attachments` with RLS
- [ ] Supabase Realtime subscription for message delivery
- [ ] Conversation list
- [ ] Message thread view
- [ ] Send/receive messages
- [ ] Unread count badge
- [ ] File attachment in messages
- [ ] Read status tracking
- [ ] Admin oversight capability

### 3.2 Notifications

- [ ] `notifications`, `notification_preferences`, `notification_delivery_log` tables
- [ ] In-app notification dropdown
- [ ] Email notification Edge Function (via Resend)
- [ ] SMS notification Edge Function (via Twilio, feature-flagged)
- [ ] Notification preference management
- [ ] Delivery retry logic
- [ ] Notification events for all core actions

### 3.3 Stripe Subscriptions

- [ ] `subscriptions`, `stripe_events` tables
- [ ] `create-checkout-session` Edge Function
- [ ] `create-portal-session` Edge Function
- [ ] `stripe-webhook` Edge Function (full implementation)
- [ ] Subscription status display
- [ ] Feature gating in Edge Functions
- [ ] Trial period handling
- [ ] Plan upgrade/downgrade
- [ ] Payment failure notifications

### 3.4 WeWeb Pages — Phase 3

- [ ] Messaging inbox
- [ ] Message thread
- [ ] Notification centre
- [ ] Billing / subscription page
- [ ] Plan selection page
- [ ] Invoice history

---

## Phase 4: Administration and Production Readiness

**Goal:** Complete admin tooling, verification workflows, reporting, data management, security hardening, monitoring, and documentation.

### 4.1 Verification Workflows

- [ ] Credential review queue (compliance reviewer)
- [ ] Document viewer with signed URL
- [ ] Approve / reject credential with reason
- [ ] Expiry monitoring and renewal reminders
- [ ] Verification status dashboard

### 4.2 Reporting

- [ ] Admin reporting dashboard (aggregates)
- [ ] Organisation reporting (own data)
- [ ] Materialized views for performance
- [ ] Data export for admins
- [ ] CSV export for organisation data

### 4.3 Audit and Data Management

- [ ] Complete audit log viewer (admin)
- [ ] Account deletion request workflow
- [ ] Data export (GDPR) workflow
- [ ] Soft-delete and anonymization implementation
- [ ] Document retention enforcement

### 4.4 Monitoring and Alerting

- [ ] Sentry configured for WeWeb (browser SDK)
- [ ] Sentry configured for Edge Functions
- [ ] PostHog configured
- [ ] Supabase health monitoring
- [ ] Stripe payment failure alerts
- [ ] Credential expiry alerts (cron Edge Fn)

### 4.5 Security Testing

- [ ] RLS automated tests covering all roles and scenarios
- [ ] Booking conflict race condition tests
- [ ] Webhook replay attack tests
- [ ] Unauthorized document access tests
- [ ] Cross-organization data isolation tests
- [ ] Suspended account session tests

### 4.6 Performance Testing

- [ ] Search response time under load
- [ ] Booking throughput
- [ ] Query plan review for critical paths

### 4.7 Documentation and Knowledge Transfer

- [ ] All Phase 0 documents reviewed and finalized
- [ ] Deployment runbook
- [ ] Backup and restore runbook
- [ ] Credential rotation runbook
- [ ] Admin user guide
- [ ] Knowledge transfer sessions

---

## Milestone Acceptance Checklists

### Phase 1 Acceptance

- [ ] Users can register, verify email, and log in
- [ ] Role assignment works and is enforced in RLS
- [ ] Professionals can create and edit profiles
- [ ] Organisations can create and manage team members
- [ ] Credential upload flow works (all file types, size limits)
- [ ] Admin can view user list and suspend accounts
- [ ] RLS tests pass for Phase 1 tables
- [ ] No service-role key in WeWeb
- [ ] Suspended users cannot access protected resources

### Phase 2 Acceptance

- [ ] Organisations can create and publish jobs and shifts
- [ ] Professionals can search for jobs
- [ ] Organisations can search for professionals
- [ ] Professionals can apply; organisations can accept/reject
- [ ] Booking stored procedure prevents conflicts (automated test passes)
- [ ] Availability calendar works in UTC with local timezone display
- [ ] No duplicate bookings created in race condition test

### Phase 3 Acceptance

- [ ] Messaging works in real time (Supabase Realtime)
- [ ] Email notifications delivered for core events
- [ ] Stripe Checkout completes successfully in test mode
- [ ] Stripe webhook updates subscription status correctly
- [ ] Feature gating blocks actions for unsubscribed orgs
- [ ] Webhook replay attack is rejected (idempotency test)

### Phase 4 Acceptance

- [ ] Compliance reviewer can approve/reject credentials with full audit trail
- [ ] Admin reporting shows accurate aggregates
- [ ] Data export produces correct GDPR package
- [ ] Account deletion workflow completes (soft-delete then anonymization)
- [ ] All security tests pass
- [ ] Sentry captures errors in production
- [ ] Performance targets met (search < 500ms p95)
- [ ] Documentation complete and reviewed by EarlyEd team
