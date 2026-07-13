# 10 — Risk & Limitation Register

Likelihood (L) and Impact (I) rated Low / Med / High.

| ID | Risk | L | I | Mitigation | Owner |
|----|------|---|---|-----------|-------|
| R1 | Authorization logic leaks into WeWeb visibility rules | Med | High | RLS is the enforcement layer; frontend rules are UX only; RLS test suite gates merges | Eng |
| R2 | Service-role key or Stripe secret exposed in frontend | Low | High | Secrets only in Edge Function secrets; CI secret-scan; code review rule | Eng |
| R3 | Booking race conditions / double-booking | Med | High | Exclusion constraint + `FOR UPDATE` + idempotency keys + tests ([06](06-booking-conflict-strategy.md)) | Eng |
| R4 | Replayed/forged Stripe webhooks corrupt billing state | Med | High | Signature verification + `stripe_events` idempotency ledger + tests ([08](08-stripe-architecture.md)) | Eng |
| R5 | Sensitive credential documents exposed | Low | High | Private buckets, signed URLs (≤60s), authz re-check, malware-scan gate, audit ([07](07-secure-document-architecture.md)) | Eng |
| R6 | Cross-tenant data access | Low | High | `app.is_org_member()` predicates on every org-scoped table; persona deny tests | Eng |
| R7 | WeWeb vendor lock-in | Med | Med | All business logic in Postgres/Edge; documented APIs; frontend replaceable ([14](14-cost-and-scaling.md)) | Product |
| R8 | Supabase platform limits (connections, function timeouts, Realtime quotas) | Med | Med | Connection pooling (pgbouncer/Supavisor), pagination, monitor quotas, scale plan | Eng |
| R9 | PII over-retention / non-compliant deletion | Med | High | Deletion matrix + soft-delete + scheduled purge + legal-hold exceptions ([12](12-data-retention-deletion-matrix.md)) | Legal/Eng |
| R10 | Full-dataset loading into browser (perf + leak) | Med | Med | Server-side filtered RPCs, pagination, indexes; code review rule | Eng |
| R11 | Email/SMS deliverability & spoofing | Med | Med | SPF/DKIM/DMARC on EarlyEd domain; provider suppression lists; delivery logs + retry | Eng |
| R12 | Audit log tampering | Low | High | Append-only (no U/D policy); inserts via `SECURITY DEFINER`; separate retention | Eng |
| R13 | Admin over-privilege | Med | Med | Split admin roles (platform/compliance/finance); scoped RLS; audit on access | Product/Eng |
| R14 | Data residency requirements (AU childcare context) | Med | Med | Choose AU Supabase region; document residency; keep exports portable ([14](14-cost-and-scaling.md)) | Legal/Eng |
| R15 | Migration/rollback errors in production | Low | High | Forward-only migrations, tested on staging, backup before apply, rollback plan ([15](15-deployment.md)) | Eng |
| R16 | Malware in uploaded documents | Med | High | Type/size allowlist + scan-before-download gate + quarantine | Eng |
| R17 | Rate-limit abuse / spam (messaging, auth, search) | Med | Med | Supabase Auth rate limits + per-user throttles in Edge Functions + DB constraints | Eng |
| R18 | Unresolved business rules (see below) block build | Med | Med | Track assumptions; confirm with EarlyEd before dependent implementation | Product |

## Open assumptions & unresolved business rules

These are **assumptions** to be confirmed with EarlyEd; dependent implementation should
not proceed on guesses:

1. **Jurisdiction:** primary market is Australia (ABN, Working-With-Children Check). Data
   residency defaults to an AU Supabase region. *Confirm.*
2. **Who pays:** organizations subscribe; professionals use the platform free. *Confirm
   whether professionals ever pay.*
3. **Payment for shifts:** the platform matches/books but does **not** process wage
   payments between org and professional in this release (marketplace only). *Confirm.*
4. **Verification authority:** credential verification is manual by compliance reviewers;
   no automated third-party check integration in this release. *Confirm providers.*
5. **Plan tiers & entitlements:** `starter/growth/enterprise` limits are placeholders.
   *Confirm exact seat/post/feature limits and pricing.*
6. **Messaging moderation:** admins may read messages only where legally permitted;
   default is off pending legal guidance. *Confirm policy.*
7. **Retention durations:** financial (7 years) and audit (per policy) are placeholders.
   *Confirm legal retention periods.*
8. **SMS scope:** which events default to SMS vs email. *Confirm.*
