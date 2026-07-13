# Architecture Recommendation

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0 — Initial Release  
**Date:** 2026-07-13  
**Status:** Pending stakeholder review

---

## Executive Summary

EarlyEd should be built as a **multi-tenant SaaS marketplace** with a **WeWeb presentation layer** and a **Supabase backend** where PostgreSQL holds business rules, authorization, and data integrity. Third-party services handle billing, communications, and observability. Core logic lives in the database and Edge Functions so the frontend can be replaced without rebuilding domain logic.

---

## Recommended Stack

### Frontend — WeWeb

| Decision | Rationale |
|----------|-----------|
| WeWeb as SPA builder | Rapid responsive UI, Supabase native integration, reusable components |
| Role-aware navigation | UX only; routes gated by auth state, not by security |
| Server-side data fetching | All list/search/filter via Supabase RPC or filtered queries with RLS |
| No service-role key in WeWeb | Anon key + user JWT only; privileged ops via Edge Functions |

WeWeb responsibilities:
- Authentication UI (Supabase Auth SDK)
- Dashboards, forms, calendars, messaging UI
- Realtime subscriptions for messages/notifications
- Stripe Checkout redirect (session created server-side)
- Design system from Google Stitch export (Inter, Material Symbols, calm blue/teal palette)

WeWeb must **not**:
- Enforce authorization alone
- Store Stripe secrets or service keys
- Process webhooks
- Calculate subscription entitlements client-side

### Backend — Supabase

| Component | Use |
|-----------|-----|
| PostgreSQL 15+ | Source of truth, RLS, constraints, triggers, materialized views |
| Supabase Auth | Email/password, magic link, MFA-ready, session management |
| Row-Level Security | Primary authorization layer on every sensitive table |
| Edge Functions (Deno) | Stripe webhooks, signed URL issuance, admin actions, notification dispatch |
| Realtime | Messages, notifications, conversation unread counts |
| Storage | Private credential documents; public org logos with signed access for private files |

### Additional Services

| Service | Purpose | Owner |
|---------|---------|-------|
| Stripe | Org subscriptions, Customer Portal, invoices | EarlyEd |
| Resend/Postmark/SendGrid | Transactional email | EarlyEd |
| Twilio | Optional SMS | EarlyEd |
| Sentry | Error monitoring (WeWeb + Edge Functions) | EarlyEd |
| PostHog | Product analytics (privacy-configured) | EarlyEd |

---

## System Context Diagram

```mermaid
flowchart TB
    subgraph clients [Clients]
        WEB[WeWeb App - Desktop/Tablet/Mobile]
    end

    subgraph earlyed [EarlyEd Owned Infrastructure]
        WW[WeWeb Project]
        SB[(Supabase PostgreSQL + Auth + RLS)]
        ST[Supabase Storage]
        EF[Edge Functions]
        RT[Supabase Realtime]
    end

    subgraph external [External Services]
        STRIPE[Stripe Billing]
        EMAIL[Email Provider]
        SMS[Twilio SMS]
        SENTRY[Sentry]
        PH[PostHog]
    end

    WEB --> WW
    WW -->|Anon key + JWT| SB
    WW -->|Signed uploads| ST
    WW --> RT
    EF --> SB
    EF --> ST
    EF --> STRIPE
    EF --> EMAIL
    EF --> SMS
    STRIPE -->|Webhooks| EF
    WEB --> SENTRY
    EF --> SENTRY
    WEB --> PH
```

---

## Layered Architecture

### 1. Presentation (WeWeb)

- Pages grouped by role: Professional, Organization, Admin
- Shared layout components: sidebar, top bar, bottom nav (mobile), bento cards
- Workflows: auth refresh, pagination, search debounce, file upload to Storage via signed policy
- Environment-specific Supabase URL/anon key via WeWeb environment variables (non-secret)

### 2. API / Integration (Supabase Client + Edge Functions)

**Direct client access (RLS-protected):**
- CRUD on owned resources (profile, availability, applications)
- Read public/searchable data via views or RPC with server-side filters
- Realtime channels scoped by RLS

**Edge Function required:**
- Stripe Checkout session creation
- Stripe webhook processing
- Credential document download URL generation
- Bulk admin operations
- Account deletion finalization
- Notification fan-out with rate limits
- MFA enrollment (future)

### 3. Domain (PostgreSQL)

- Normalized schema with enum/lookup tables
- Exclusion constraints for booking overlaps
- Unique constraints for duplicate prevention
- Stored procedures for atomic booking confirmation
- Audit triggers on sensitive tables
- Materialized views for admin reporting

### 4. Infrastructure

- Three Supabase projects: dev, staging, prod
- GitHub Actions: migration lint, RLS test runner, Edge Function deploy
- Backups: Supabase PITR + documented restore runbook

---

## Data Flow Patterns

### Authentication

```
User → WeWeb login form → Supabase Auth → JWT
JWT → PostgreSQL (auth.uid()) → RLS policies → filtered rows
```

Suspended/deleted users: `profiles.account_status` checked in RLS helper `auth.is_active_user()`.

### Search (Professionals)

```
Org user → WeWeb search form → RPC search_professionals(filters)
  → PostGIS distance + indexed filters → paginated results
  → Only approved public profile fields returned
```

No full-table fetch to browser.

### Booking Confirmation

```
Org approves application → Edge Function OR RPC confirm_booking(idempotency_key)
  → BEGIN transaction
  → SELECT ... FOR UPDATE on shift slot
  → Check credentials, availability, account status
  → Insert booking with exclusion constraint
  → COMMIT → emit notification event
```

### Credential Upload

```
Professional → request upload URL (Edge Function) → short-lived signed upload
  → Storage private bucket → metadata row in credential_documents
  → Reviewer access via RLS role + audit log on download
```

---

## Environment Strategy

| Env | Supabase | Stripe | WeWeb | Domain |
|-----|----------|--------|-------|--------|
| Development | Dev project | Test mode | Preview | localhost / dev subdomain |
| Staging | Staging project | Test mode | Staging site | staging.earlyed.com |
| Production | Prod project | Live mode | Production | app.earlyed.com |

Secrets in Supabase Edge Function secrets and CI — never in WeWeb public variables.

---

## Scalability Considerations

| Concern | Approach |
|---------|----------|
| Search performance | GIN/GiST indexes, PostGIS for geo, cursor pagination |
| Booking contention | DB transactions + exclusion constraints + idempotency keys |
| Messaging volume | Realtime per-conversation channels; archive old messages |
| Reporting | Materialized views refreshed on schedule |
| Document storage | Supabase Storage with lifecycle rules; S3 migration path documented |
| Multi-region | Start single-region (AU preferred for data residency); document future read replicas |

---

## Frontend Replacement / Portability

Business logic placement priority:
1. PostgreSQL (constraints, RLS, functions)
2. Edge Functions (external integrations)
3. WeWeb (presentation only)

Document all RPC signatures and Edge Function contracts in OpenAPI-style docs for future frontend migration.

---

## Assumptions Requiring Confirmation

1. Primary data residency: Australia (AU Supabase region if available)
2. ABN/regulatory fields target Australian childcare compliance (WWCC, etc.)
3. Single currency initially (AUD)
4. Organization billing only (professionals free tier or org-paid model)
5. No native mobile apps in v1 (responsive WeWeb only)

---

## Recommendation

**Proceed with WeWeb + Supabase** as specified, with strict RLS-first security, Edge Functions for all privileged workflows, and phased delivery per milestone plan. Do not begin full WeWeb page build until Phase 0 artifacts are approved.
