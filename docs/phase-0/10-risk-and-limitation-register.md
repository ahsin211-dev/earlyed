# Risk and Limitation Register (Initial)

## Legend

- Impact: High / Medium / Low
- Likelihood: High / Medium / Low
- Priority: derived from impact + likelihood

## Risk register

| ID | Risk | Impact | Likelihood | Priority | Mitigation | Residual risk |
|---|---|---|---|---|---|---|
| R1 | Cross-organization data leakage through weak RLS | High | Medium | Critical | Default-deny RLS, SQL policy tests, peer review of policies | Medium |
| R2 | Booking race conditions causing double confirmations | High | Medium | Critical | Transactional function, exclusion constraints, row locks, idempotency keys | Low |
| R3 | Unauthorized credential document access | High | Medium | Critical | Private storage, signed URL issuance via Edge Function, access audit logs | Medium |
| R4 | Stripe webhook replay/forgery changes entitlements | High | Medium | Critical | Signature verification, `stripe_events` dedupe, transactional handlers | Low |
| R5 | Over-permissioned admin roles expose sensitive data | High | Medium | High | Granular admin role matrix, scoped policies, action audits | Medium |
| R6 | Frontend-only logic bypassed via direct API calls | High | High | Critical | Backend validation and RLS for all privileged operations | Medium |
| R7 | Notification provider outage impacts time-sensitive shifts | Medium | Medium | Medium | Retry queues, fallback channels, in-app notification center | Medium |
| R8 | Data retention errors violate legal obligations | High | Medium | High | Deletion matrix, legal-hold flags, scheduled retention jobs | Medium |
| R9 | Poor indexing causes degraded search and scheduling performance | Medium | Medium | Medium | Query plan tuning, composite indexes, summary tables/materialized views | Low |
| R10 | Account/session abuse (credential stuffing, spam messaging) | Medium | Medium | Medium | Rate limits, anomaly logging, optional MFA architecture | Medium |

## Platform limitations and constraints

### WeWeb constraints

- Complex permission logic cannot rely on frontend conditions.
- Large client-side datasets degrade UX; all heavy filtering must be backend-driven.
- Realtime-rich views need careful optimization for mobile clients.

### Supabase constraints

- Policy complexity can become hard to maintain without strict naming/testing conventions.
- Edge Function cold starts may affect burst workflows (use retries and async design).
- Realtime subscription volume should be limited to targeted channels.

### Third-party dependency constraints

- Stripe outages can delay subscription sync events.
- Email/SMS provider delivery variances impact notification latency.
- Malware scanning provider SLAs may delay document approval timelines.

## Vendor lock-in risks and portability strategy

| Area | Lock-in risk | Portability countermeasure |
|---|---|---|
| WeWeb page/workflow layer | Medium | Keep business logic in DB/functions; document API contracts. |
| Supabase Auth/Storage | Medium | Abstract auth claims and file metadata schemas; keep export tools. |
| Stripe billing model | Medium | Internal `subscriptions` state model decoupled from provider payload shape. |
| Notification providers | Low-Medium | Use provider-agnostic event and template model in DB. |

## Data residency and governance considerations

- Confirm region selection for Supabase project(s) before production cutover.
- Ensure provider regions and legal terms align with childcare/education compliance obligations.
- Define DPA/retention obligations for logs, attachments, and exports.

## Open decisions to resolve before Milestone 1 completion

1. Exact compliance obligations by operating jurisdiction(s).
2. Legal policy for admin message visibility and escalation audits.
3. Data retention durations by record class (financial, booking, credential, support).
4. Accepted malware scanning provider and SLA requirements.
5. Required payout/payroll integrations (if platform evolves toward worker payments).
