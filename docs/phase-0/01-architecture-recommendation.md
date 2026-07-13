# 1. Architecture Recommendation

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Executive Summary

EarlyEd will be built as a **three-tier secure SaaS platform**:

1. **Presentation tier** — WeWeb (responsive, role-aware UI)
2. **Application tier** — Supabase Edge Functions (privileged workflows, webhooks, signed URLs)
3. **Data tier** — PostgreSQL with RLS, constraints, and stored procedures

All authorization flows through the database. WeWeb renders UI based on data the authenticated user is permitted to read — it does not enforce security.

## System Context Diagram

```mermaid
C4Context
    title EarlyEd Platform Context

    Person(professional, "Childcare Professional", "Manages profile, availability, applications")
    Person(org_user, "Organization User", "Posts jobs, books shifts, manages team")
    Person(admin, "Platform Admin", "Moderation, verification, support")
    Person(reviewer, "Compliance Reviewer", "Reviews credentials")

    System(earlyed, "EarlyEd Platform", "Workforce marketplace SaaS")

    System_Ext(stripe, "Stripe", "Subscriptions & billing")
    System_Ext(email, "Email Provider", "Transactional email")
    System_Ext(sms, "Twilio", "SMS notifications")
    System_Ext(sentry, "Sentry", "Error monitoring")
    System_Ext(posthog, "PostHog", "Analytics")

    Rel(professional, earlyed, "Uses")
    Rel(org_user, earlyed, "Uses")
    Rel(admin, earlyed, "Administers")
    Rel(reviewer, earlyed, "Reviews")

    Rel(earlyed, stripe, "Webhooks + API")
    Rel(earlyed, email, "Send notifications")
    Rel(earlyed, sms, "Send SMS")
    Rel(earlyed, sentry, "Report errors")
    Rel(earlyed, posthog, "Track events")
```

## Container Diagram

```mermaid
C4Container
    title EarlyEd Containers

    Person(user, "Authenticated User")

    Container(weweb, "WeWeb App", "WeWeb", "Responsive SPA, role-aware navigation")
    ContainerDb(supabase_auth, "Supabase Auth", "GoTrue", "JWT sessions, MFA-ready")
    ContainerDb(postgres, "PostgreSQL", "Supabase", "RLS, constraints, business logic")
    Container(edge, "Edge Functions", "Deno", "Bookings, webhooks, signed URLs")
    Container(storage, "Supabase Storage", "S3-compatible", "Private credential documents")
    Container(realtime, "Supabase Realtime", "WebSocket", "Messages, notifications")
    Container(stripe, "Stripe", "SaaS", "Billing")

    Rel(user, weweb, "HTTPS")
    Rel(weweb, supabase_auth, "Anon key + JWT")
    Rel(weweb, postgres, "PostgREST (RLS-scoped)")
    Rel(weweb, edge, "Invoke with user JWT")
    Rel(weweb, realtime, "Subscribe (RLS-scoped)")
    Rel(edge, postgres, "Service role (server only)")
    Rel(edge, storage, "Signed URL generation")
    Rel(stripe, edge, "Webhook events")
```

## Layer Responsibilities

### WeWeb (Frontend)

| Responsibility | Implementation |
|----------------|----------------|
| Authentication UI | Supabase Auth plugin (email/password, magic link) |
| Data display | Supabase data bindings filtered by RLS |
| Forms & workflows | Reusable components; submit via RPC or Edge Functions |
| Role-aware navigation | Driven by `user_roles` query results, not hardcoded assumptions |
| File upload UI | Upload to Storage via Edge Function (validates + returns path) |
| Search UI | Debounced calls to `search_professionals` / `search_opportunities` RPCs |
| Stripe Checkout | Redirect to Checkout URL from Edge Function |
| **NOT responsible for** | Permission enforcement, price calculation, webhook processing, service keys |

### PostgreSQL (Data + Authorization)

| Responsibility | Implementation |
|----------------|----------------|
| Data model | Normalized tables with FKs, checks, unique constraints |
| Authorization | RLS policies on every sensitive table |
| Booking conflicts | `EXCLUDE` constraints + transactional stored procedures |
| Search | Indexed queries via security-definer RPCs with explicit filters |
| Audit trail | `audit_logs` table, append-only for users |
| Subscription state | `subscriptions` table synced from Stripe webhooks only |
| Idempotency | `stripe_events`, booking `idempotency_key` unique constraints |

### Edge Functions (Privileged Application Logic)

| Function | Purpose |
|----------|---------|
| `create-booking` | Validates credentials, availability, conflicts; uses row locking |
| `stripe-webhook` | Verifies signature, idempotent event processing |
| `get-signed-document-url` | Issues time-limited signed URLs after access check |
| `upload-credential` | Validates file type/size, stores privately, creates record |
| `send-notification` | Fan-out to in-app, email, SMS with preferences |
| `create-checkout-session` | Creates Stripe Checkout with server-side price IDs |
| `export-user-data` | GDPR-style data export for deletion workflow |

### External Integrations

All integration accounts are owned by EarlyEd Technologies. Credentials stored in Supabase project secrets (per environment).

## Data Flow Examples

### Professional applies for a shift

```
WeWeb → INSERT applications (RLS: professional owns row)
      → Trigger/Edge Function → notification to org
      → audit_logs entry
```

### Organization confirms booking

```
WeWeb → invoke create-booking Edge Function (idempotency key)
      → Edge Function validates JWT + org membership
      → SELECT ... FOR UPDATE on shift row
      → CALL create_booking_secure() stored procedure
      → EXCLUDE constraint prevents overlap
      → INSERT booking, UPDATE shift slots
      → notifications + audit log
      → return booking to WeWeb
```

### Credential document download

```
WeWeb → invoke get-signed-document-url (document_id)
      → Edge Function checks RLS-equivalent access (owner or reviewer)
      → audit_logs: document_access
      → return signed URL (5 min TTL)
      → WeWeb opens URL (never stores permanent URL)
```

## Environment Architecture

```
┌─────────────────┐     ┌─────────────────┐     ┌─────────────────┐
│   Development   │     │     Staging     │     │   Production    │
│  supabase local │     │ earlyed-staging │     │  earlyed-prod   │
│  WeWeb Dev      │     │ WeWeb Staging   │     │ WeWeb Production│
│  Stripe Test    │     │ Stripe Test     │     │ Stripe Live     │
└─────────────────┘     └─────────────────┘     └─────────────────┘
         │                       │                       │
         └───────────────────────┴───────────────────────┘
                    GitHub (migrations, functions, docs, tests)
```

## Technology Decisions

See [ADR-001: WeWeb + Supabase Architecture](adr/001-weweb-supabase-architecture.md).

## UI/UX Alignment (Google Stitch)

Design tokens extracted from the Stitch export:

| Token | Value | Usage |
|-------|-------|-------|
| Primary | `#0058be` | CTAs, brand, active nav |
| Secondary | `#006b5f` | Success accents, teal highlights |
| Background | `#F8FAFC` | Page background |
| Surface | `#FFFFFF` | Cards, panels |
| On-surface | `#131b2e` | Primary text |
| Muted | `#64748B` | Secondary text |
| Success | `#10B981` | Verified, approved |
| Warning | `#F59E0B` | Expiring, pending |
| Danger | `#EF4444` | Rejected, errors |
| Font | Inter | All typography |
| Icons | Material Symbols Outlined | Consistent iconography |
| Border radius | 8–32px (contextual) | Cards: 16–32px; buttons: 8–12px |

Full design system: [`docs/design/design-system.md`](../design/design-system.md)  
WeWeb page inventory: [`docs/design/weweb-page-inventory.md`](../design/weweb-page-inventory.md)

## Scalability Considerations

| Concern | Approach |
|---------|----------|
| Search at scale | PostGIS for geo, GIN indexes for arrays, paginated RPCs |
| Messaging | Realtime channels scoped by `conversation_id`; RLS on messages |
| Reporting | Materialized views refreshed on schedule; admin-only access |
| File storage | Private buckets per environment; lifecycle policies for retention |
| Connection pooling | Supabase pooler; avoid long transactions in Edge Functions |

## Assumptions (Require Business Confirmation)

1. **Primary market:** Australia (ABN field, WWCC terminology) — confirm before localization
2. **Stripe billing entity:** Organization-level subscriptions only (not per-professional)
3. **Credential verification:** Manual reviewer workflow initially; registry API integration is Phase 4+
4. **Messaging moderation:** Architecture supports it; legal review required before admin read access
5. **Data residency:** Supabase region to be confirmed (likely `ap-southeast-2` Sydney)

## Next Steps After Review

1. Approve architecture and role matrix
2. Provision EarlyEd-owned Supabase, Stripe, WeWeb projects (dev/staging/prod)
3. Begin Phase 1: Auth, roles, profiles, organizations, core RLS
