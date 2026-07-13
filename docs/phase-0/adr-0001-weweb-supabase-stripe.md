# ADR 0001: WeWeb + Supabase + Stripe Architecture

## Status

Proposed for stakeholder review.

## Context

EarlyEd Technologies needs a secure childcare and early-education workforce
platform connecting professionals, organizations, reviewers, administrators,
finance/support staff, and schedulers. The platform must support credential
verification, private document workflows, search/matching, jobs, shifts,
bookings, scheduling, messaging, notifications, subscriptions, reporting, data
retention, audit logs, and administrative controls.

The attached Google Stitch export shows a polished enterprise SaaS UI direction
with professional, organization, admin, scheduling, messaging, and credential
management surfaces. The implementation must not treat frontend visibility as
security.

## Decision

Use:

- **WeWeb** for the responsive SaaS frontend, reusable components, layouts, and
  UX workflows.
- **Supabase Auth** for authentication.
- **Supabase PostgreSQL** for normalized domain data, constraints, RLS,
  transactional booking functions, search, reporting foundations, and audit
  records.
- **Supabase Edge Functions** for privileged workflows, provider integrations,
  rate-limited operations, signed document access, Stripe webhooks, notification
  dispatch, and admin actions.
- **Supabase Storage** initially for private credential documents and message
  attachments, with an S3-compatible migration path documented.
- **Stripe Billing** for subscriptions, Checkout, Customer Portal, payment
  failure handling, invoice history, and subscription lifecycle events.
- **Sentry** for error monitoring and **PostHog or approved equivalent** for
  privacy-aware product analytics.

## Consequences

Positive:

- WeWeb accelerates frontend delivery while Supabase owns authorization and data
  integrity.
- PostgreSQL RLS and constraints provide a strong security boundary against
  direct API access.
- Edge Functions keep secrets and privileged provider operations out of the
  browser.
- Stripe webhooks provide reliable subscription truth and support idempotency.
- Core business logic remains portable to another frontend later.

Tradeoffs:

- RLS policy design and testing become critical engineering work.
- WeWeb/Supabase integration patterns must be documented to avoid logic drift.
- Supabase plan selection must be revisited as compliance, backup, log retention,
  and support requirements mature.
- Private document workflows require careful signed URL, audit, malware scan,
  and retention implementation.
- Booking conflict prevention requires database-level transaction design, not
  simple CRUD.

## Alternatives considered

| Alternative | Reason not selected for initial release |
| --- | --- |
| WeWeb-only workflows with simple Supabase tables | Fails security requirement because authorization, booking conflicts, Stripe webhooks, and document access cannot rely on frontend logic |
| Fully custom frontend from day one | More frontend engineering surface before validating marketplace workflows; does not materially improve backend security if Supabase remains required |
| Agency-owned backend/plugins | Violates EarlyEd ownership and portability requirements |
| Firebase-first backend | Strong product ecosystem, but PostgreSQL constraints/RLS and relational booking/search requirements fit Supabase/PostgreSQL better |
| Xano/custom API backend | Viable, but adds another proprietary/business-logic layer and weakens PostgreSQL-native constraint/RLS strategy |

## Review questions

- Does EarlyEd require Supabase Team/Enterprise features at launch for SSO,
  compliance posture, support SLAs, backup retention, or dashboard access
  controls?
- Which country/state regulatory requirements determine credential and data
  retention rules?
- Which identity/background-check providers are approved?
- Which subscription plans and feature gates should exist at launch?
- Should production frontend be WeWeb-hosted or exported/self-hosted?

