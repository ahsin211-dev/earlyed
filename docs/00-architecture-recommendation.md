# Architecture Recommendation — EarlyEd Technologies

## Executive Summary

EarlyEd Technologies requires a multi-role SaaS marketplace connecting childcare professionals and early-education organisations. This document recommends a production-grade architecture based on WeWeb (frontend), Supabase (backend), Stripe (billing), and a set of approved third-party services.

The stack is chosen for:

- **Speed to production** — Supabase provides Auth, PostgreSQL, Realtime, Storage, and Edge Functions in a single managed platform.
- **Security by default** — PostgreSQL Row-Level Security (RLS) enforces data isolation at the database layer, independent of the frontend.
- **Platform ownership** — EarlyEd Technologies owns every account, credential, and data asset.
- **Portability** — Business logic lives in PostgreSQL functions and Supabase Edge Functions. The WeWeb frontend can be replaced without rebuilding the backend.

---

## Architecture Diagram (Conceptual)

```
┌─────────────────────────────────────────────────────────────────┐
│                         End Users                               │
│         (Professionals, Org Owners, Managers, Admins)           │
└──────────────────────────┬──────────────────────────────────────┘
                           │ HTTPS
                           ▼
┌─────────────────────────────────────────────────────────────────┐
│                    WeWeb (Frontend SaaS)                         │
│  - Responsive pages (mobile, tablet, desktop)                   │
│  - Role-aware navigation (driven by verified server claims)     │
│  - No auth secrets, no service keys                             │
│  - Calls Supabase via anon key + JWT only                       │
└──────────────────────────┬──────────────────────────────────────┘
                           │ Supabase JS SDK / REST API (anon key + JWT)
                           ▼
┌─────────────────────────────────────────────────────────────────┐
│                  Supabase (Backend Platform)                     │
│                                                                  │
│  ┌─────────────────┐  ┌──────────────────┐  ┌───────────────┐  │
│  │  Supabase Auth  │  │  PostgreSQL +RLS  │  │  Edge Fns     │  │
│  │  JWT sessions   │  │  Business logic   │  │  (Deno/TS)    │  │
│  │  Email/OAuth    │  │  Stored procs     │  │  Stripe hooks │  │
│  └─────────────────┘  └──────────────────┘  │  Doc signing  │  │
│                                              │  Notifications│  │
│  ┌─────────────────┐  ┌──────────────────┐  └───────────────┘  │
│  │ Supabase Storage│  │  Realtime        │                      │
│  │ Private buckets │  │  Messaging, Notif│                      │
│  │ Signed URLs     │  │  (RLS protected) │                      │
│  └─────────────────┘  └──────────────────┘                      │
└──────────┬───────────────────────┬──────────────────────────────┘
           │                       │
           ▼                       ▼
┌─────────────────┐    ┌────────────────────────────────────────┐
│  Stripe         │    │  Third-Party Services                   │
│  Subscriptions  │    │  - Resend / Postmark (email)           │
│  Webhooks       │    │  - Twilio (SMS)                        │
│  Customer Portal│    │  - Sentry (error monitoring)           │
└─────────────────┘    │  - PostHog (analytics)                 │
                       └────────────────────────────────────────┘
```

---

## Technology Stack

| Layer | Technology | Rationale |
|---|---|---|
| Frontend | WeWeb | No-code/low-code with custom JS; rapid UI iteration |
| Auth | Supabase Auth | JWT, email/magic-link, MFA-ready |
| Database | PostgreSQL 15+ (Supabase) | ACID, RLS, stored procedures, full-text search |
| Backend functions | Supabase Edge Functions (Deno/TypeScript) | Server-side logic; no service keys in frontend |
| File storage | Supabase Storage (S3-compatible) | Private buckets, signed URLs, RLS integration |
| Realtime | Supabase Realtime | Messaging, notifications; RLS enforced channels |
| Billing | Stripe | Industry standard; webhook-verified subscription state |
| Email | Resend (primary) | Simple API, developer-friendly, reliable deliverability |
| SMS | Twilio | Programmable SMS; optional, feature-flagged |
| Monitoring | Sentry | Frontend and Edge Function error capture |
| Analytics | PostHog | Self-hostable option; privacy-friendly |
| Version control | GitHub | Migrations, Edge Functions, tests, documentation |

---

## Key Architectural Decisions

### 1. Security is enforced in PostgreSQL, not WeWeb

Every data-access policy is implemented as a PostgreSQL RLS policy. WeWeb visibility conditions, role flags in frontend state, and hidden navigation items are UX conveniences only — they cannot be relied upon for security.

**Decision:** All sensitive reads, writes, and state transitions are gated by RLS policies, database constraints, or Edge Functions with server-side JWT verification.

### 2. No service-role key in the frontend

The Supabase service-role key bypasses RLS. It must never appear in WeWeb variables, plugin configuration, or any browser-accessible context.

**Decision:** The service-role key is used only in Edge Functions running in Supabase's server environment.

### 3. Roles are stored in JWT claims via database function

Supabase Auth supports custom JWT claims through a `auth.users` hook or a PostgreSQL function. User roles are stored in the `user_roles` table and injected into JWT claims at token issue/refresh time.

**Decision:** WeWeb reads `auth.jwt().app_metadata.roles` for UI rendering. The database validates the same claim in every RLS policy.

### 4. Booking conflicts are prevented at the database layer

Concurrent shift acceptances can cause race conditions. Frontend checks are insufficient.

**Decision:** Booking conflict prevention uses PostgreSQL exclusion constraints on overlapping tstzrange intervals, combined with `SELECT FOR UPDATE` row locking inside stored procedures, called from Edge Functions.

### 5. Documents use private storage with short-lived signed URLs

Credential documents must never be publicly accessible.

**Decision:** All documents are stored in private Supabase Storage buckets. Access is granted only by Edge Functions that verify the requesting user's role and generate time-limited signed URLs (15-minute expiry for sensitive documents).

### 6. Stripe webhook state is canonical

The Supabase `subscriptions` table reflects only Stripe's confirmed state. The frontend never sets subscription tier.

**Decision:** All subscription state changes are processed exclusively through verified Stripe webhook events in an Edge Function.

### 7. Environments

Three isolated Supabase projects: `development`, `staging`, `production`.

Each has:
- Separate database
- Separate Auth configuration
- Separate Storage buckets
- Separate Stripe webhook endpoints
- Separate Edge Function deployments
- Separate environment variable sets

---

## Data Flow — Critical Paths

### Booking a Shift

```
WeWeb → Edge Fn (book-shift) → JWT verify → RLS check →
PostgreSQL stored proc (book_shift_atomic) →
  - Check professional availability
  - Check credential requirements
  - Acquire row lock on shift
  - Check conflict exclusion constraint
  - INSERT booking
  - UPDATE shift filled_count
  - INSERT audit_log
→ Return confirmation → WeWeb → Show confirmation modal
```

### Credential Document Access

```
WeWeb → Edge Fn (get-signed-url) → JWT verify →
Check user owns credential OR has reviewer role (in DB) →
Supabase Storage: createSignedUrl (900s max) →
Return URL → WeWeb renders document viewer
```

### Stripe Webhook

```
Stripe → Edge Fn (stripe-webhook) →
  - Verify Stripe-Signature header
  - Check stripe_events table for idempotency (event_id)
  - Process event type
  - Update subscriptions table
  - Update organization feature flags
  - INSERT audit_log
  - Mark event processed
→ Return 200
```

---

## Environment Variable Strategy

All secrets are managed through Supabase Secrets (for Edge Functions) and environment-specific configuration. No secret appears in WeWeb project variables. See `.env.example` for the full inventory.

---

## Scalability Considerations

- PostgreSQL indexes on all foreign keys, status columns, location searches (PostGIS), and full-text search columns.
- Materialized views for reporting aggregates, refreshed on schedule.
- Supabase connection pooler (pgBouncer) enabled for production.
- Edge Functions are stateless and scale horizontally.
- Realtime channels scoped per conversation/user to limit broadcast surface.
- File uploads go directly to Supabase Storage (client-side upload with signed upload URL); Edge Functions are not in the upload data path.

---

## Limitations and Trade-offs

See `09-risk-register.md` for full details. Key limitations:

- WeWeb has limited offline capability — not suitable for field-based apps requiring offline-first.
- Supabase Realtime has message-size limits; large file attachments must use Storage.
- PostgreSQL full-text search is sufficient for Phase 2; Elasticsearch/Typesense should be evaluated if advanced relevance ranking is required in Phase 3+.
- Supabase free tier is not suitable for production. Pro plan minimum.
