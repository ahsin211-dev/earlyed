# ADR-001: WeWeb + Supabase Architecture

**Status:** Proposed  
**Date:** 2026-07-13  
**Deciders:** EarlyEd Technologies, Engineering  

## Context

EarlyEd requires a multi-role SaaS marketplace for childcare workforce management with credential verification, job/shift matching, bookings, messaging, subscriptions, and administrative controls. The platform must be production-ready, secure, scalable, and fully owned by EarlyEd Technologies.

## Decision

Adopt a **WeWeb frontend + Supabase backend** architecture with business logic enforced in PostgreSQL (RLS, constraints, stored procedures) and Supabase Edge Functions for privileged workflows.

## Rationale

### WeWeb (Frontend)

- Visual builder accelerates responsive UI delivery across desktop, tablet, and mobile
- Native Supabase integration for Auth and data binding
- Reusable components and workflows reduce duplication
- EarlyEd retains full project ownership and export portability

### Supabase (Backend)

- PostgreSQL provides normalized relational data, RLS, constraints, and transactional integrity
- Supabase Auth handles email/password, magic links, MFA-ready JWT sessions
- Edge Functions (Deno) run server-side validation without exposing service keys
- Realtime supports messaging and notification delivery
- Storage supports private credential documents with signed URL access
- Migrations, RLS tests, and Edge Functions live in this Git repository

### Supporting Services

| Service | Role |
|---------|------|
| Stripe | Organization subscription billing |
| Resend/Postmark/SendGrid | Transactional email |
| Twilio | Optional SMS |
| Sentry | Error monitoring |
| PostHog | Product analytics |

## Consequences

### Positive

- Clear separation: UI in WeWeb, authorization in PostgreSQL, privileged logic in Edge Functions
- EarlyEd owns all accounts and credentials
- Backend is frontend-agnostic; WeWeb can be replaced without rebuilding core logic
- RLS provides defense-in-depth beyond application layer

### Negative / Mitigations

| Risk | Mitigation |
|------|------------|
| WeWeb vendor limitations on complex logic | Keep logic in PostgreSQL and Edge Functions |
| Supabase connection pooling limits at scale | Monitor pooler usage; upgrade plan; read replicas |
| Edge Function cold starts | Keep functions lean; use database for heavy work |
| WeWeb cannot hold service-role keys | All privileged ops via Edge Functions with user JWT validation |

## Alternatives Considered

| Alternative | Rejected Because |
|-------------|------------------|
| Custom Next.js + Node API | Higher build cost; spec explicitly targets WeWeb |
| Firebase | Weak relational model and RLS for complex multi-tenant marketplace |
| Agency-hosted backend | Violates platform ownership requirement |
| Frontend-only permission checks | Fails security requirements |

## Compliance

This ADR satisfies Phase 0 requirement for confirmed WeWeb + Supabase architecture.
