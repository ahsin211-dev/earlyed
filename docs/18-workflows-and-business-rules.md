# 18 — Workflow & Business-Rule Documentation

Authoritative business rules enforced in the database/Edge layer. Rules marked *(confirm)*
are assumptions pending EarlyEd sign-off (see [risk register](10-risk-register.md)).

## Onboarding
- A new auth user auto-provisions a `profiles` row + default notification preferences
  (trigger `on_auth_user_created`).
- Role selection during onboarding assigns a platform role (`professional`) or creates an
  organization (making the creator `owner`). Role writes are server-side only.
- Terms/privacy consent is recorded in `consent_records` with document + version + timestamp.

## Professional profile & visibility
- A professional controls `visibility` (`private` / `organizations` / `public`) and which
  fields are public (`public_fields`).
- Only `verified`, opted-in professionals appear in discovery search / public views.
- Sensitive fields are never exposed via public views or unauthorized queries (RLS).

## Credential lifecycle
`draft → submitted → under_review → approved | rejected`; `approved → expired` on expiry;
`approved → renewal_required` before expiry (reminder). Owners edit only in
`draft/submitted/renewal_required`. Status decisions are made by reviewers/admins.
Documents must be `scan_status = 'clean'` before they can be downloaded.

## Jobs & shifts
- Creatable by org roles `owner/manager/recruiter`.
- Status: `draft → published → paused → filled → completed`; plus `cancelled`, `archived`.
- Only `published` + public/invite-only jobs are visible to non-members.

## Applications, invitations, bookings
- One application per (job, professional); one invitation per (job, professional).
- Bookings are created ONLY via `app.accept_booking` (server-side) which enforces:
  authorized actor, active + verified professional, required approved/unexpired
  credentials, open slots, no overlapping active booking, and idempotency.
- Booking status: `confirmed → in_progress → completed`; plus `cancelled`, `no_show`,
  `disputed` (transitions validated by trigger).
- A professional cannot hold two overlapping active bookings (exclusion constraint).

## Availability
- Recurring weekly rules + date-specific exceptions (leave/unavailable). Stored in UTC;
  displayed in the user's timezone. `max_weekly_hours` optional cap.

## Messaging
- Only conversation members read/write messages; attachments are private and member-scoped.
- Admins may access messages only where legally permitted (default off) — always audited.

## Notifications
- Events dispatched per user channel preferences (in-app/email/SMS). Deliveries are logged,
  retried on failure, and idempotent per `idempotency_key`.

## Billing
- Org `owner` manages subscription via Stripe Checkout / Customer Portal (Edge Functions).
- Subscription state is projected from verified Stripe webhooks only; feature entitlements
  derive from `app.org_entitlement(org)` server-side.
- `past_due`/`canceled` orgs are limited after any grace period.

## Suspension & deletion
- Suspended/deactivated accounts lose all privileged access immediately.
- Deletion follows the grace-period → purge/anonymize workflow with legal-hold exceptions.

## Money & pricing rules
- Prices/amounts are chosen server-side from an allowlist; client-supplied prices are
  ignored.
- The platform does not process wage payments between orgs and professionals in this
  release *(confirm)*.
