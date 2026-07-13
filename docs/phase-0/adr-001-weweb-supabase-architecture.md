# ADR-001: WeWeb + Supabase Architecture

**Status:** Proposed  
**Date:** 2026-07-13  
**Deciders:** EarlyEd Technologies (pending approval)

---

## Context

EarlyEd requires a production-ready childcare workforce SaaS platform with multi-role access, credential verification, marketplace matching, bookings, messaging, and subscriptions. The platform must be owned and controlled by EarlyEd, with strong security and the ability to evolve or replace frontend components.

Options considered:
1. **WeWeb + Supabase** (selected)
2. Custom Next.js + Supabase
3. Low-code backend (Bubble, etc.) + custom frontend
4. Fully custom React + Node + PostgreSQL

---

## Decision

Adopt **WeWeb** for the frontend presentation layer and **Supabase** (PostgreSQL, Auth, RLS, Edge Functions, Realtime, Storage) as the backend platform.

---

## Rationale

| Factor | WeWeb + Supabase |
|--------|------------------|
| Time to market | Fast UI iteration with Supabase native integration |
| Security | RLS in PostgreSQL; no custom auth server to maintain |
| Ownership | EarlyEd owns both WeWeb project and Supabase org |
| Scalability | PostgreSQL scales; Supabase managed infrastructure |
| Cost | Predictable SaaS pricing at early stage |
| Portability | Business logic in SQL + Edge Functions survives frontend change |

WeWeb is acceptable because authorization is **not** delegated to WeWeb — only UX visibility.

---

## Consequences

### Positive

- Reduced backend boilerplate (Auth, Storage, Realtime included)
- Version-controlled SQL migrations in GitHub
- Strong data isolation via RLS
- Stripe and email integrate cleanly via Edge Functions

### Negative

- WeWeb platform constraints on complex UI (calendars, rich messaging)
- Team needs PostgreSQL/RLS expertise
- Dual skill set: WeWeb + Supabase

### Neutral

- Google Stitch designs translate to WeWeb components manually
- Three environments require three Supabase projects

---

## Compliance with Requirements

| Requirement | How |
|-------------|-----|
| No agency-owned backends | EarlyEd Supabase org |
| No service key in frontend | Edge Functions only |
| RLS on all sensitive tables | Migration policy |
| Stripe webhook server-side | Edge Function |
| Document privacy | Storage + RLS + signed URLs |

---

## Alternatives Rejected

**Custom Next.js + Supabase:** Higher initial build cost; acceptable future migration path if WeWeb limits hit.

**Bubble/low-code backend:** Weak RLS story; vendor lock-in on business logic.

**Fully custom stack:** Longest time to market; higher maintenance burden for EarlyEd small team.

---

## Review Trigger

Revisit this ADR if:
- WeWeb cannot implement scheduling UX acceptably by Phase 2 demo
- Supabase region/compliance blocks launch
- MAU exceeds WeWeb/Supabase cost efficiency thresholds documented in risk register
