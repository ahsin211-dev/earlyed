# 10. Risk and Limitation Register

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Risk Matrix Legend

| Likelihood | Impact | Priority |
|------------|--------|----------|
| Low / Medium / High | Low / Medium / High / Critical | P1 (highest) – P4 |

## Technical Risks

| ID | Risk | L | I | P | Mitigation | Owner |
|----|------|---|---|---|------------|-------|
| T1 | WeWeb cannot implement complex client logic | M | M | P2 | Keep all business logic in PostgreSQL + Edge Functions | Tech Lead |
| T2 | RLS policy performance degradation at scale | M | H | P2 | Index policy columns; monitor slow queries; materialized views for reports | Backend |
| T3 | Supabase connection pool exhaustion | L | H | P3 | Use pooler; avoid long transactions; upgrade plan | DevOps |
| T4 | Edge Function cold start latency | M | L | P4 | Lean functions; database-heavy logic | Backend |
| T5 | Booking race conditions | M | H | P1 | EXCLUDE constraints + FOR UPDATE + idempotency (POC complete) | Backend |
| T6 | Stripe webhook replay/duplicate | M | H | P1 | Idempotent `stripe_events` table (POC complete) | Backend |
| T7 | Private document URL leakage | L | C | P1 | Signed URLs only; short TTL; audit downloads | Backend |
| T8 | Realtime message subscription leaks | L | H | P2 | RLS on messages; channel per conversation | Backend |
| T9 | PostGIS query complexity | M | M | P3 | Bounded radius search; pagination; query timeouts | Backend |
| T10 | WeWeb vendor lock-in | M | M | P3 | Backend-agnostic API; documented component inventory | Tech Lead |

## Security Risks

| ID | Risk | L | I | P | Mitigation | Owner |
|----|------|---|---|---|------------|-------|
| S1 | Service role key exposed in WeWeb | L | C | P1 | Architecture forbids; CI scan for keys | Security |
| S2 | Client-side role spoofing | M | C | P1 | RLS + DB roles only; never trust JWT claims | Backend |
| S3 | Cross-organization data access | M | C | P1 | RLS org scoping; automated cross-org tests | Backend |
| S4 | Credential document unauthorized access | M | C | P1 | Private storage + signed URL Edge Function | Backend |
| S5 | SQL injection via Edge Functions | L | H | P2 | Parameterized queries; Supabase client | Backend |
| S6 | Stripe price manipulation from client | L | H | P1 | Server-side price IDs only | Backend |
| S7 | Account takeover (weak passwords) | M | H | P2 | Supabase password policy; optional MFA Phase 1+ | Backend |
| S8 | Audit log tampering | L | H | P2 | No user UPDATE/DELETE on audit_logs | Backend |
| S9 | Suspended user retains session | M | M | P2 | `is_account_active()` in all RLS policies | Backend |
| S10 | Messaging content legal exposure | M | H | P3 | Moderation-ready architecture; legal review before admin access | Legal/Product |

## Business / Compliance Risks

| ID | Risk | L | I | P | Mitigation | Owner |
|----|------|---|---|---|------------|-------|
| B1 | Incorrect credential retention period | M | H | P2 | Legal review of deletion matrix; state-specific rules | Legal |
| B2 | WWCC registry API unavailable | H | M | P3 | Manual verification workflow Phase 1; API Phase 4+ | Product |
| B3 | Subscription tier features undefined | H | M | P2 | Business workshop before Phase 3 | Product |
| B4 | Australian data residency requirements | M | H | P2 | Select Supabase region (ap-southeast-2); document in architecture | Tech Lead |
| B5 | Professional classification (contractor vs employee) | M | M | P3 | Platform is marketplace only; terms of service clarity | Legal |
| B6 | Children's data in platform | L | C | P2 | Platform manages workforce, not children; minimize child PII | Product |

## Operational Risks

| ID | Risk | L | I | P | Mitigation | Owner |
|----|------|---|---|---|------------|-------|
| O1 | No backup restore tested | M | C | P2 | Quarterly restore drill; PITR on Supabase Pro | DevOps |
| O2 | Single Supabase project failure | L | C | P3 | Backups; documented recovery; multi-env isolation | DevOps |
| O3 | Email delivery failures | M | M | P3 | Delivery logs; retry logic; fallback provider | Backend |
| O4 | Key personnel dependency | M | H | P3 | Documentation; knowledge transfer; Git-owned infra | Tech Lead |
| O5 | Environment config drift | M | M | P3 | IaC migrations; CI deploy; env variable inventory | DevOps |

## Platform Limitations

### WeWeb

| Limitation | Impact | Workaround |
|------------|--------|------------|
| No server-side code execution | Cannot run privileged logic | Edge Functions |
| Limited complex state management | Multi-step wizards harder | Workflow components; URL state |
| Vendor-hosted builder | Platform updates may break bindings | Pin versions; regression test |
| Custom code blocks limited | Complex UI patterns | HTML/CSS components |
| No native Stripe webhook handling | Cannot process payments server-side | Edge Functions |
| Export portability | WeWeb project not fully portable | Document rebuild path |

### Supabase

| Limitation | Impact | Workaround |
|------------|--------|------------|
| Edge Function 150s timeout | Long exports may fail | Background jobs; chunked processing |
| Connection limits on free/pro | Scale ceiling | Pooler; plan upgrade |
| RLS complexity | Harder to debug | Helper functions; test suite |
| Storage egress costs | Document-heavy orgs | CDN; lifecycle policies |
| No built-in malware scan | Upload risk | Integrate third-party scanner |
| Realtime channel limits | High concurrency messaging | Channel per conversation |

### Stripe

| Limitation | Impact | Workaround |
|------------|--------|------------|
| AU GST handling | Tax compliance | Stripe Tax or manual |
| Webhook ordering not guaranteed | State sync edge cases | Idempotent upsert by subscription ID |
| No per-seat for professionals | Billing model | Organization-level only |

## Vendor Lock-in Assessment

| Component | Lock-in Level | Migration Path |
|-----------|---------------|----------------|
| PostgreSQL schema | Low | Standard SQL export |
| Supabase Auth | Medium | Export users; custom JWT issuer |
| Supabase Realtime | Medium | Replace with Socket.io + RLS API |
| WeWeb frontend | High | Rebuild in React/Next.js using same API |
| Stripe | Low | Standard billing API |
| Edge Functions (Deno) | Low | Port to Node/Deno anywhere |

## Data Residency

- **Recommendation:** Supabase project in `ap-southeast-2` (Sydney)
- Stripe data processed per Stripe's AU entity
- Email/SMS provider regions to be confirmed
- Document storage follows Supabase region

## Assumptions Requiring Sign-off

| # | Assumption | Risk if Wrong |
|---|------------|---------------|
| 1 | Australia-primary market | Wrong compliance framework |
| 2 | Organization-level billing only | Revenue model mismatch |
| 3 | Manual credential verification initially | Slower onboarding |
| 4 | No child data stored | Scope creep into CMS |
| 5 | English-only Phase 1 | i18n rework needed |

## Review Schedule

- **Phase gate reviews** at end of each phase
- **Risk register update** monthly during active development
- **Security review** before production launch
- **Penetration test** in Phase 4
