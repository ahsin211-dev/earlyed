# Development Milestones, Risks, Limitations, and Acceptance

This document avoids calendar estimates. Scope is described by technical
components, review gates, dependencies, and risk.

## Development milestone plan

### Phase 0: Paid planning and technical validation

Deliver and approve:

- Architecture decision record for WeWeb + Supabase + Stripe.
- Platform ownership model.
- Role and permission matrix.
- Initial ERD.
- RLS strategy and test persona plan.
- Booking-conflict proof of concept using PostgreSQL transactions,
  row locking, unique constraints, exclusion constraints, and idempotency keys.
- Secure document-access proof of concept using private storage and signed URLs.
- Stripe webhook proof of concept with signature verification and idempotent
  event storage.
- Risk and limitation register.
- Recurring cost assumptions and procurement checklist.
- Migration/portability strategy.

Acceptance checklist:

- Stakeholders approve the permission model and admin separation-of-duties.
- Legal/compliance confirms document retention assumptions to convert into
  migrations.
- Technical owner validates Supabase plan/compliance requirements.
- Product owner confirms subscription plans and feature gates.
- Security owner approves initial RLS and document access approach.

### Phase 1: Foundation

Build:

- Supabase project structure and local development workflow.
- Versioned SQL migrations for profiles, roles, organizations, members,
  professional profiles, credential structure, audit logs, and base lookup data.
- RLS policies and SQL tests for foundation tables.
- Supabase Auth configuration: email/password, email verification, password
  reset, optional magic-link architecture, MFA-ready claims.
- Account status enforcement.
- WeWeb base project structure, responsive design system, role-aware navigation,
  dashboard layout, auth forms, onboarding flows, profile forms, organization
  forms, credential upload UI shell.
- Base admin dashboard for users, organizations, and credential queue metadata.
- Development, staging, and production environment configuration.

Acceptance checklist:

- No service-role key or secret is present in WeWeb public configuration.
- Foundation RLS tests pass for anonymous, professional, org, reviewer, and admin
  personas.
- Suspended users fail privileged access tests.
- Users can complete auth and onboarding flows in staging.
- Admin actions are audited.

### Phase 2: Marketplace

Build:

- Jobs, shifts, requirements, applications, invitations, availability, and
  bookings migrations.
- Server-side search RPCs with pagination, indexes, counts, and filters.
- Booking confirmation/cancellation functions with conflict prevention.
- Matching-engine scaffolding for future score computation.
- WeWeb job/shift posting, professional search, opportunity search,
  application, invitation, booking modal, and calendar views.
- SQL tests for duplicate applications, duplicate bookings, overlapping shifts,
  capacity races, unavailable professionals, suspended accounts, and missing
  credentials.

Acceptance checklist:

- WeWeb never loads full datasets for browser-only filtering.
- Concurrent booking tests allow only valid capacity and reject overlaps.
- Search results expose approved public profile fields only.
- Organization members cannot access another organization's jobs/bookings.
- Calendar displays UTC-backed times in the user's local time zone.

### Phase 3: Communication and billing

Build:

- Conversations, members, messages, attachments, notifications, preferences,
  delivery logs, subscriptions, and Stripe event migrations.
- Realtime message and in-app notification subscriptions with RLS.
- Transactional email/SMS dispatch functions and retry tracking.
- Stripe Checkout, Customer Portal, webhook verification, subscription snapshot
  sync, payment failure handling, and feature gating.
- WeWeb messaging layout, notification dropdown, billing/settings pages, invoice
  history, subscription status, and payment issue states.
- Edge Function tests for webhooks, duplicate events, provider failures, and
  subscription transitions.

Acceptance checklist:

- Stripe webhook replay does not duplicate side effects.
- Feature gates are based on PostgreSQL subscription state synced from verified
  webhooks.
- Conversation participants cannot read or send outside authorized threads.
- Attachment downloads use signed URLs and produce access logs.
- Failed email/SMS deliveries are tracked and retryable.

### Phase 4: Administration and production readiness

Build:

- Full verification workflows, reporting, audit dashboards, support cases,
  data exports, deletion workflows, retention jobs, backup procedures, and
  platform configuration.
- Monitoring and alerting in Sentry/Supabase/provider dashboards.
- Performance tests for search, dashboards, booking concurrency, and RLS-heavy
  queries.
- Security test suite: direct API attempts, modified payloads,
  cross-organization access, unauthorized document access, duplicate booking
  attempts, replayed Stripe webhooks, expired signed URLs, suspended-account
  sessions.
- Admin user guide, runbooks, deployment docs, backup/recovery plan, migration
  strategy, and knowledge-transfer material.

Acceptance checklist:

- Production release checklist is complete and signed off.
- Restore procedure has been tested against staging.
- RLS tests and Edge Function tests are required in CI.
- Security review findings are resolved or risk-accepted.
- EarlyEd owns all accounts, secrets, domains, and repositories.

## Risk and limitation register

| Risk or limitation | Impact | Mitigation |
| --- | --- | --- |
| WeWeb visibility rules are not security boundaries | Unauthorized users could call Supabase APIs directly if backend is weak | Enforce all access through RLS, constraints, and Edge Functions |
| WeWeb platform lock-in | Future frontend migration may be costly if business logic lives in WeWeb | Keep business logic in PostgreSQL, Edge Functions, and documented APIs |
| Supabase RLS policy complexity | Incorrect policies can expose or block sensitive data | Use helper functions, policy matrix, pgTAP tests, code review, and least-privilege views |
| Credential documents contain sensitive personal data | Privacy breach or regulatory issue | Private storage, signed URLs, audit access logs, retention rules, malware scanning |
| Booking race conditions | Double booking, over-capacity shifts, trust loss | Row locks, exclusion constraints, unique constraints, transactional functions, concurrency tests |
| Subscription state drift | Incorrect feature access or billing disputes | Verified Stripe webhooks, idempotent event table, reconciliation job |
| Admin over-permissioning | Internal privacy/security risk | Separate platform, compliance, finance, and support roles; audit every sensitive action |
| Ambiguous regulatory requirements | Wrong credential, retention, or consent workflows | Confirm jurisdiction and legal requirements before migrations are finalized |
| AI verification claims in Stitch copy | Product liability if automation is inaccurate | Launch with human review and automation-ready metadata; add AI only after provider/legal approval |
| Supabase plan limitations | Backup, log retention, compliance, SSO, and support may be insufficient | Choose Pro/Team/Enterprise after compliance review; document upgrade triggers |
| Realtime scale and RLS overhead | Messaging/notifications could become slow at scale | Index RLS predicates, limit channels, paginate, load test, and use server fanout where needed |
| SMS cost and compliance | High cost or sender-registration delays | Use SMS selectively; configure spend limits and compliant templates |
| Analytics privacy | Accidental capture of sensitive childcare or credential data | Event allowlist, PII scrubbing, no document/message bodies in analytics |
| Data deletion vs legal retention | Accidental loss of audit/financial/booking records or over-retention | Implement deletion matrix and legal holds before deletion automation |
| Cross-environment leakage | Test data, secrets, or webhooks could affect production | Separate projects/accounts/secrets/domains and environment-specific webhook endpoints |

## Indicative implementation sizing

This sizing is for commercial and delivery planning only. It should be refined
after Phase 0 review, jurisdiction confirmation, subscription-plan definition,
and provider selection.

| Workstream | Technical size | Drivers |
| --- | --- | --- |
| Foundations: Auth, profiles, roles, organizations, base admin | Large | RLS-first schema, multi-role onboarding, account status enforcement, admin separation-of-duties, WeWeb design system |
| Credentials and verification | Large | Private documents, signed URLs, reviewer queue, renewal reminders, audit trail, retention rules, malware-scanning-ready states |
| Marketplace search, jobs, shifts, applications | Large | Indexed server-side filtering, saved searches, role-specific workflows, public/private profile boundaries |
| Booking and scheduling | Large/high-risk | Transactional confirmation functions, exclusion constraints, recurring availability, time zones, conflict indicators |
| Messaging and notifications | Medium-large | Realtime with RLS, attachments, unread counts, delivery preferences, email/SMS retries |
| Stripe subscriptions and feature gating | Medium-large | Checkout, portal, webhook verification, idempotency, dunning, invoice history, plan transitions |
| Admin, reporting, deletion/export | Large | Least-privilege internal roles, audit logs, support cases, data exports, retention workflows, summary reporting |
| Production readiness | Large | CI tests, RLS/security tests, monitoring, backups, deployment docs, runbooks, accessibility, performance testing |

Commercial estimates should include product ownership, design review, legal and
compliance input, QA/security review, WeWeb implementation, Supabase/PostgreSQL
engineering, Edge Function engineering, documentation, and knowledge transfer.

## Data retention and deletion matrix

Final retention periods require legal approval. Initial implementation should
support these categories without hard-coding unapproved durations.

| Data category | Action on user deletion request | Retention reason | Implementation note |
| --- | --- | --- | --- |
| Auth login credentials | Disable immediately, delete/anonymize after approved workflow | Account security and recovery window | Supabase Auth admin operation via Edge Function/runbook |
| Basic profile PII | Hide immediately after deactivation; delete or anonymize after retention window | Privacy and marketplace removal | Keep surrogate ID for audit references |
| Professional public profile | Unpublish immediately | User privacy | Remove from public/search views via status |
| Credential metadata | Retain while legally/business required, then delete/anonymize | Compliance and dispute history | Separate metadata from document files |
| Credential document files | Delete when retention permits and no legal hold exists | Sensitive document minimization | Private bucket deletion job with audit log |
| Verification decisions | Retain or anonymize per legal requirements | Compliance audit trail | Do not cascade-delete from credential owner |
| Applications/invitations | Retain or anonymize depending on booking/legal needs | Marketplace history and disputes | Remove contact details where possible |
| Bookings | Retain business record; anonymize user PII where allowed | Scheduling, disputes, tax/accounting, safety | Never careless cascade delete |
| Messages | Retain or delete based on policy and legal hold | Support/dispute evidence and privacy | Need legal decision before admin visibility |
| Payment/subscription records | Retain | Accounting, tax, dispute, Stripe reconciliation | Store Stripe IDs and minimum required metadata |
| Audit logs | Retain append-only | Security, compliance, legal defense | Users cannot modify/delete their logs |
| Support cases | Retain or anonymize | Support continuity and legal evidence | Separate sensitive attachments |
| Analytics events | Delete/anonymize user identifiers where feasible | Privacy and product analytics | Avoid PII capture from the start |
| Data exports | Delete after expiry | Data minimization | Signed URL expiry and scheduled cleanup |

## Testing strategy

### Automated tests

- SQL RLS tests for all personas and allowed/denied scenarios.
- Database constraint tests for statuses, foreign keys, uniqueness, check
  constraints, and exclusion constraints.
- Booking conflict tests including concurrent attempts.
- Edge Function tests for payload validation, auth, rate limits, signed URLs,
  Stripe webhooks, and notification dispatch.
- Webhook idempotency tests for duplicated and out-of-order Stripe events.
- Subscription synchronization tests for checkout, trialing, active, past_due,
  canceled, and unpaid states.
- API validation tests for malformed, modified, and cross-tenant payloads.

### Manual tests

- WeWeb responsive desktop/tablet/mobile layouts.
- Auth flows: signup, verification, reset, session expiry, logout.
- Role-based journeys for professional, org owner, manager, scheduler,
  reviewer, finance/support admin, and platform admin.
- Credential upload, review, rejection, renewal, and signed download flows.
- Search/filter/pagination/counts and empty/loading/error states.
- Calendar day/week/month views and time-zone display.
- Messaging, attachments, unread counts, and notification preferences.
- Billing checkout, portal, invoices, failed payment states, and feature gates.
- Admin user management, suspension, exports, deletion request workflow, and
  audit logs.
- Accessibility: labels, focus states, keyboard navigation, error summaries,
  screen-reader semantics, contrast, and status indicators beyond color.
- Cross-browser testing for current Chrome, Safari, Firefox, and mobile browsers.

### Security tests

- Direct Supabase REST/RPC access with anon and authenticated tokens.
- Modified request payloads attempting role escalation or org switching.
- Cross-organization data access attempts.
- Unauthorized credential document and message attachment access.
- Duplicate application and duplicate booking attempts.
- Concurrent shift acceptance race tests.
- Replayed Stripe webhook events.
- Expired signed URL access.
- Suspended/deactivated/deleted account sessions.
- Attempts to update/delete audit logs.

## Documentation inventory for production readiness

The repository should ultimately include:

- System architecture document and ADRs.
- Database ERD and table definitions.
- SQL migration and rollback notes.
- RLS policy matrix and tests.
- User role and permission matrix.
- Workflow documentation.
- Business-rule documentation.
- WeWeb page/component/workflow inventory.
- API and Edge Function documentation.
- Webhook inventory.
- Third-party service inventory.
- Environment variable inventory.
- Deployment instructions.
- Backup and recovery plan.
- Data retention, deletion, and export plan.
- Testing documentation.
- Admin user guide.
- Knowledge-transfer material.

## Portability and migration strategy

- Keep domain logic in PostgreSQL functions and Edge Functions.
- Document every RPC and Edge Function as if consumed by a non-WeWeb frontend.
- Prefer normalized PostgreSQL data over WeWeb-only collections.
- Avoid private WeWeb plugins for auth, billing, document security, or
  compliance workflows.
- Use Supabase migrations so the schema can be recreated outside the dashboard.
- Store files in private buckets with clear path conventions to simplify future
  S3 migration.
- Keep analytics and monitoring provider calls behind documented integration
  points.
- Create data export jobs for user, organization, billing snapshot, booking,
  credential metadata, and audit data.

## Procurement checklist

Before production launch, EarlyEd should verify and record:

- WeWeb selected seat and hosting/self-hosting plan.
- Supabase plan and add-ons, backup retention, log retention, PITR needs, SSO,
  support tier, and compliance requirements.
- Stripe account country, tax requirements, Billing pricing model, plan/price
  IDs, webhook endpoints, and customer portal configuration.
- Email provider domain authentication, sending limits, template approval, and
  suppression handling.
- SMS provider sender registration, region support, consent requirements, and
  spend controls.
- Sentry plan, PII scrubbing, retention, alert channels, and error budgets.
- Analytics platform plan, event allowlist, data retention, and privacy settings.
- Storage limits, malware scanning provider, backup policy, and data residency.

