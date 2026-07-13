# Development Milestone Plan (Technical Scope)

This plan intentionally describes **technical scope and dependencies**, not calendar estimates.

## Milestone 0 - Planning and technical validation

### Deliverables

- Architecture decision record
- Ownership and governance model
- Role/permission matrix
- Initial ERD
- RLS strategy baseline
- Booking conflict POC
- Secure document access POC
- Stripe webhook/idempotency POC
- Risk register and platform limitation report

### Exit checklist

- [ ] Security model reviewed by product + engineering leads
- [ ] Critical unresolved business rules documented
- [ ] POC tests demonstrate conflict/doc/webhook controls

## Milestone 1 - Foundation

### Components

- Auth flows (email/password, verification, reset, optional magic link)
- Profiles and onboarding by role
- Organizations, locations, members, and role assignments
- Credential data model and initial upload pipeline
- Base admin dashboard shell
- Core RLS policies + SQL tests
- Environment separation (dev/staging/prod)

### Exit checklist

- [ ] Auth + consent tracking implemented
- [ ] Tenant isolation tests passing
- [ ] Credential upload private-path flow operational
- [ ] Admin can manage users/orgs with scoped permissions

## Milestone 2 - Marketplace and scheduling

### Components

- Jobs/shifts lifecycle
- Applications and invitations
- Availability rules/exceptions
- Booking acceptance flow with conflict prevention
- Search filters, pagination, and saved searches
- Matching architecture scaffolding (score-ready)

### Exit checklist

- [ ] No overlapping confirmed bookings possible
- [ ] Duplicate application/booking prevention validated
- [ ] Search APIs server-side and indexed
- [ ] Status transitions constrained by DB rules

## Milestone 3 - Communication and billing

### Components

- Messaging with conversation/member RLS
- Notifications (in-app/email/SMS preferences + delivery logs)
- Stripe Checkout + Billing Portal
- Webhook ingestion, idempotency, and subscription synchronization
- Feature gates by entitlement

### Exit checklist

- [ ] Messaging participant isolation verified
- [ ] Notification retry/failure tracking active
- [ ] Stripe status matches DB entitlement state
- [ ] Replay webhook tests pass

## Milestone 4 - Admin, governance, readiness

### Components

- Verification queues and reviewer tooling
- Audit logging completion and reporting views
- Data export/deletion workflows and retention matrix
- Monitoring, alerts, backup and restore runbooks
- Security validation and performance validation
- Documentation and knowledge transfer

### Exit checklist

- [ ] Audit logs immutable and queryable by authorized admin roles
- [ ] Deletion/export workflows implemented per policy
- [ ] Recovery drill completed
- [ ] Final acceptance checklist completed across user journeys

## Cross-cutting quality gates (all milestones)

- Migration-reviewed schema changes only
- RLS regression tests in CI
- Edge Function tests for privileged operations
- Error instrumentation (Sentry) and operational dashboards
- Security review for each privileged endpoint
