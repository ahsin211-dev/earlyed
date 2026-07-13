# Risk and Limitation Register

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Risk Scoring

| Likelihood | Impact | Priority |
|------------|--------|----------|
| L: Low, M: Medium, H: High | L/M/H | P1 Critical, P2 High, P3 Medium, P4 Low |

---

## Technical Risks

| ID | Risk | L | I | P | Mitigation | Owner |
|----|------|---|---|---|------------|-------|
| T1 | RLS policy gaps expose cross-tenant data | M | H | P1 | Automated RLS test suite per migration; security review | Backend |
| T2 | Booking race conditions fill shifts over capacity | M | H | P1 | DB transactions, exclusion constraints, PoC validated | Backend |
| T3 | WeWeb used as sole authorization layer | M | H | P1 | Architecture mandate; code review checklist | All |
| T4 | Service role key exposed in WeWeb | L | H | P1 | Never embed; scan exports; CI check | WeWeb |
| T5 | Stripe webhook replay/desync | M | M | P2 | Idempotent event store; signature verification | Backend |
| T6 | Signed URL leakage for credentials | M | H | P1 | Short TTL; download via audited Edge Function | Backend |
| T7 | Supabase Realtime scaling for high message volume | M | M | P3 | Channel per conversation; archive policy | Backend |
| T8 | PostGIS query performance at scale | M | M | P3 | Indexed geo; result limits; materialized search | Backend |
| T9 | WeWeb platform limitations for complex calendar UX | M | M | P3 | Custom JS components; evaluate calendar library | WeWeb |
| T10 | Edge Function cold start latency | M | L | P4 | Keep functions warm for critical paths (paid tier) | DevOps |

---

## Platform & Vendor Risks

| ID | Risk | L | I | P | Mitigation | Owner |
|----|------|---|---|---|------------|-------|
| V1 | WeWeb vendor lock-in | H | M | P3 | Business logic in PostgreSQL + documented APIs | Architecture |
| V2 | Supabase outage | L | H | P2 | Status monitoring; backup restore runbook; comms plan | EarlyEd Ops |
| V3 | Supabase region / data residency (AU) | M | H | P2 | Confirm project region; document sub-processors | EarlyEd Legal |
| V4 | WeWeb pricing scale at high page views | M | M | P3 | Cost monitoring; static marketing on CDN if needed | Product |
| V5 | Stripe account under wrong entity | L | H | P1 | EarlyEd-owned account from day one | Finance |
| V6 | Third-party email deliverability | M | M | P3 | SPF/DKIM setup; dedicated domain; retry logic | Ops |

---

## Security & Compliance Risks

| ID | Risk | L | I | P | Mitigation | Owner |
|----|------|---|---|---|------------|-------|
| S1 | WWCC/identity document breach | L | H | P1 | Private storage; RLS; audit downloads; no public URLs | Security |
| S2 | GDPR/Privacy Act non-compliance | M | H | P1 | Deletion matrix; export workflow; consent tracking | Legal |
| S3 | Insufficient audit trail for compliance | M | H | P2 | Immutable audit_logs; triggers on sensitive ops | Backend |
| S4 | Malware in uploaded documents | M | M | P2 | Scan-ready workflow; MIME validation | Backend |
| S5 | Admin over-permissioned | M | H | P2 | Capability-based admin sub-roles | Backend |
| S6 | Session hijacking | L | H | P2 | Supabase Auth defaults; HTTPS; short sessions | All |

---

## Business & Product Risks

| ID | Risk | L | I | P | Mitigation | Owner |
|----|------|---|---|---|------------|-------|
| B1 | Unresolved plan tier / pricing | H | M | P2 | Stakeholder workshop in Phase 0 gate | Product |
| B2 | Credential verification SLA undefined | M | M | P3 | Default SLA in config; queue metrics | Product |
| B3 | Professional vs org payment model unclear | M | H | P2 | Document assumption: org-paid only | Product |
| B4 | Regulatory variation by AU state | M | M | P3 | Configurable credential_types; legal review | Compliance |
| B5 | Low professional supply at launch | M | M | P3 | Marketing; free professional tier | Business |

---

## WeWeb Known Limitations

| Limitation | Impact | Workaround |
|------------|--------|------------|
| Complex client-side state | Medium | Server-driven data; minimal local state |
| Custom WebSocket beyond Supabase | Low | Use Supabase Realtime |
| Heavy computation | Medium | PostgreSQL RPCs |
| SEO for authenticated app | Low | Public landing separate |
| Version control granularity | Medium | Document component inventory; export backups |
| No native mobile apps | Medium | Responsive design; PWA optional later |

---

## Supabase Known Limitations

| Limitation | Impact | Workaround |
|------------|--------|------------|
| Connection limits on free/pro | Medium | Connection pooling; upgrade tier |
| Edge Function execution time | Medium | Chunk long jobs; use pg_cron for batch |
| Storage egress costs | Medium | Signed URL caching discipline |
| No built-in virus scan | Medium | External scan integration |
| RLS complexity debugging | Medium | pgTAP tests; policy comments |

---

## Migration & Portability

| Asset | Portability | Notes |
|-------|-------------|-------|
| PostgreSQL schema | High | Standard SQL; export anytime |
| RLS policies | High | Supabase-specific but portable to raw Postgres |
| Edge Functions | Medium | Deno/TS; rewrite for other platforms |
| WeWeb frontend | Low | Rebuild on React/Next if needed |
| Stripe data | High | Stripe owns; portable |
| Storage files | High | S3-compatible export |

**Strategy:** Keep domain logic in PostgreSQL to enable frontend replacement.

---

## Assumptions Log

| ID | Assumption | Validate By |
|----|------------|-------------|
| A1 | Australian market first (ABN, WWCC) | Product sign-off |
| A2 | AUD single currency | Finance |
| A3 | Org-only subscriptions | Product |
| A4 | English only v1 | Product |
| A5 | No in-app payments to professionals (payroll external) | Product |
| A6 | Supabase AU/Sydney region acceptable | Legal |

---

## Issue Tracking

Unresolved items from role matrix and architecture docs should be tracked as GitHub issues with label `business-rule` before Phase 1 coding begins.

---

## Review Schedule

| Register | Frequency |
|----------|-----------|
| Risk register | Each phase gate |
| Cost estimate | Quarterly |
| Vendor limitations | On platform release notes |
| Assumptions | Phase 0 gate + Phase 3 billing start |
