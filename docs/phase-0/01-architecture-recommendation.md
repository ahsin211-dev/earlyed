# EarlyEd Technologies - Architecture Recommendation (Phase 0)

## 1) Executive recommendation

Use a **WeWeb + Supabase + PostgreSQL + Edge Functions** architecture, with Stripe, transactional email, SMS, monitoring, and analytics integrated through server-side workflows.

The platform should be built with a **backend-first security model**:

- PostgreSQL schema + constraints enforce business invariants.
- Row-Level Security (RLS) enforces tenant and role access.
- Supabase Edge Functions handle privileged workflows (webhooks, moderation, bulk operations, signed URL issuance).
- WeWeb remains a presentation/workflow layer and never holds service-role secrets.

## 2) System context

```text
Users (Pro, Org, Admin) -> WeWeb frontend -> Supabase Auth + PostgREST + Realtime
                                        -> Supabase Storage (private buckets)
                                        -> Edge Functions (privileged actions)
Edge Functions <-> Stripe / Email provider / SMS provider / Malware scanner / Sentry
PostgreSQL -> Materialized views/reporting summaries -> Admin dashboards
```

## 3) Core architectural decisions

1. **Single source of truth in PostgreSQL**
   - Profiles, organizations, credentials, jobs, applications, bookings, messages, subscriptions, audit trails.
   - Domain constraints and triggers prevent invalid state transitions.

2. **Tenant isolation by organization boundaries**
   - `organization_id` propagated to tenant-scoped tables.
   - RLS checks membership and role for every query/mutation.

3. **Server-authoritative orchestration**
   - Booking acceptance, credential decisions, role changes, and Stripe sync run through SQL functions/Edge Functions.
   - Frontend sends intent; backend derives final status and permissions.

4. **Document security by design**
   - Private storage only, signed URL retrieval through vetted function.
   - Metadata table references object paths, hash, mime type, scanner status, and retention state.

5. **Idempotent event-driven integrations**
   - Stripe webhook events persisted in `stripe_events` and processed exactly once.
   - Notification events tracked with delivery attempts and dedupe keys.

## 4) Recommended environments

- **Dev**: local/isolated Supabase project + WeWeb dev app.
- **Staging**: production-like Supabase + Stripe test mode + sandbox notification providers.
- **Production**: dedicated Supabase project, production Stripe, production email/SMS.

Each environment has separate:

- Auth settings and redirect URLs
- API keys and secrets
- Storage buckets
- Sentry projects
- Analytics projects
- Domain/DNS routes

## 5) Security architecture baseline

- Supabase Auth with email verification, secure password policy, reset flow.
- Terms/privacy consent versioning tracked in DB.
- RLS on all sensitive tables.
- No direct privileged operations from client.
- Rate-limit sensitive actions in Edge Functions (auth attempts, messaging burst, upload initiation, webhook ingestion).
- Audit logging for role changes, verification actions, booking changes, credential access, exports, deletion workflows.

## 6) Performance and scale baseline

- Composite indexes aligned to search filters (location, status, verification, availability windows).
- Pagination on all list endpoints.
- Realtime only for low-latency modules (messages, in-app notifications).
- Scheduled summaries/materialized views for reporting-heavy admin pages.
- Optional geospatial indexing (`PostGIS`) for radius search and matching.

## 7) Platform ownership and portability principles

- EarlyEd owns all SaaS accounts and cloud resources.
- Domain logic concentrated in SQL + Edge Functions; WeWeb remains replaceable.
- All migrations, policies, functions, and docs versioned in Git.

## 8) Technical validation scope (Phase 0 proofs)

1. Booking conflict prevention transaction + exclusion constraints.
2. Private credential upload + signed URL access checks.
3. Stripe webhook verification + idempotent subscription sync.

## 9) UI/UX direction aligned to provided Stitch assets

The uploaded Stitch package suggests these primary experiences:

- Marketing landing page (trust, verification, enterprise positioning)
- Professional dashboard
- Executive/admin portal
- Scheduling and booking calendar
- Secure messaging workspace
- Credential/document management workspace

Implementation recommendation:

- Build shared design tokens (color, spacing, typography) in WeWeb.
- Keep calm, professional palette (blue/teal, soft neutral backgrounds).
- Use role-aware layout shell with shared navigation components.
- Keep accessibility states explicit (focus, validation, status text).

## 10) Assumptions and unresolved business rules

### Assumptions

- Primary market uses AU timezone and ABN-style identifiers.
- Organizations can have multiple locations and members across roles.
- Professionals can belong to zero or many active conversations concurrently.

### Unresolved rules requiring product/legal confirmation

1. Retention period for rejected credentials and deleted-account artifacts.
2. Which admin roles can view message content (jurisdiction/privacy constraints).
3. Dispute workflow and evidence retention for no-show/cancellation conflicts.
4. Exact trial length and grace-period policy for failed subscription payments.
5. Whether professionals can hide approved credentials from specific organizations.
