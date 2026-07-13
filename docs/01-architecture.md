# 01 — Architecture Recommendation (ADR-0001)

**Status:** Accepted (Phase 0)
**Context:** Initial production release of the EarlyEd childcare & early-education
workforce marketplace.

## 1. Decision

Build a **WeWeb + Supabase** SaaS platform where **all authorization and business rules
are enforced in PostgreSQL (Row-Level Security, constraints, stored procedures) and
Supabase Edge Functions**. The WeWeb frontend is a presentation and orchestration layer
only. Third-party integrations (Stripe, email, SMS, monitoring, analytics) are owned by
EarlyEd Technologies and integrated through server-side Edge Functions.

## 2. Rationale

- **Replaceable frontend.** Keeping business logic out of WeWeb means the UI can be
  rebuilt in React/Next/Flutter later without touching the backend of record. This
  directly mitigates WeWeb vendor lock-in (see [risk register](10-risk-register.md)).
- **Security by construction.** RLS makes the database deny-by-default. Even a leaked
  anon key cannot read another tenant's data. Frontend visibility rules are treated as
  UX, never as access control.
- **Least operational surface.** Supabase bundles Postgres, Auth, Storage, Realtime, and
  an Edge runtime, reducing the number of separately-operated services.

## 3. Component responsibilities

### 3.1 WeWeb (frontend)
- Renders responsive desktop/tablet/mobile layouts and role-aware navigation.
- Calls Supabase with the **anon key + the authenticated user's JWT** only. RLS scopes
  every request.
- Calls Edge Functions for privileged operations (booking, billing, verification,
  document access, admin actions).
- Holds **no** service-role key, Stripe secret, or provider secret.

### 3.2 Supabase Auth
- Email/password, email verification, password reset, magic link, MFA-ready.
- Issues JWTs whose `sub` is the user id. Custom role claims are **not** trusted for
  authorization; roles are read from the `user_roles` table inside RLS/functions.

### 3.3 PostgreSQL
- System of record. Normalized schema, foreign keys, check constraints, unique/exclusion
  constraints, indexes, `created_at`/`updated_at`, optimistic-locking `version` columns.
- RLS on every user-sensitive table. Helper functions (`app.current_user_id()`,
  `app.has_org_role()`, `app.is_platform_admin()`, etc.) centralize policy logic in
  `SECURITY DEFINER` functions with a locked `search_path`.
- Booking-conflict prevention via exclusion constraints + `SECURITY DEFINER` procedures
  with row locking.

### 3.4 Edge Functions (Deno)
- The **only** place service-role privileges and third-party secrets exist.
- Verify caller identity from the JWT, re-check authorization server-side, validate input,
  perform the privileged action in a transaction, and write an audit log entry.
- Functions: `stripe-webhook`, `create-checkout-session`, `create-billing-portal`,
  `booking-accept`, `document-signed-url`, `admin-user-action`, `notifications-dispatch`.

### 3.5 Storage
- Private buckets (`credentials`, `message-attachments`, `org-logos-private`,
  `exports`). Public read is disabled. Access is granted only through short-lived signed
  URLs minted by an Edge Function after an authorization check. See
  [secure document architecture](07-secure-document-architecture.md).

### 3.6 Realtime
- Used for messaging and in-app notifications. Realtime respects RLS, so subscribers only
  receive rows they are permitted to read.

## 4. Environment separation

Three isolated Supabase projects and Stripe modes:

| Environment | Supabase project | Stripe | Purpose |
|-------------|------------------|--------|---------|
| Development | `earlyed-dev` | test mode | Feature work, local `supabase start` mirrors this |
| Staging | `earlyed-staging` | test mode | Pre-prod verification, QA, UAT |
| Production | `earlyed-prod` | live mode | Real customers |

Migrations flow dev → staging → prod through CI. Secrets are stored per-environment in
Supabase Edge Function secrets and never committed. See [deployment](15-deployment.md).

## 5. Data flow examples

**Professional searches jobs:** WeWeb → PostgREST RPC `search_jobs(filters, page)` (a
`STABLE SECURITY INVOKER` function that applies server-side filtering, indexed queries,
pagination, and a result count) → rows filtered by RLS → WeWeb renders. The full dataset
is never shipped to the browser.

**Organization accepts an application (booking):** WeWeb → `booking-accept` Edge Function
→ verifies caller is an authorized org member → `SELECT ... FOR UPDATE` on relevant rows →
inserts booking (blocked by exclusion constraint if it overlaps) inside a transaction →
writes audit log → returns result. Idempotency key prevents double submission.

**Stripe subscription change:** Stripe → `stripe-webhook` Edge Function → verify
signature → dedupe by `event.id` in `stripe_events` → update `subscriptions` →
audit log. The frontend never reports subscription status.

## 6. Alternatives considered

- **Frontend-enforced permissions (rejected):** trivially bypassable via direct API calls.
- **Everything in Edge Functions, no RLS (rejected):** loses defense-in-depth; a single
  missing check exposes data. RLS is the backstop.
- **Custom Node/Nest backend instead of Supabase (deferred):** more control but higher
  ops burden; Supabase meets requirements and keeps logic portable via SQL + documented
  APIs.

## 7. Consequences

- Strong tenancy isolation and portability.
- Slightly more upfront SQL/RLS effort; mitigated by centralized helper functions and an
  automated RLS test suite.
- WeWeb platform limits (see [cost & scaling](14-cost-and-scaling.md)) must be monitored.
