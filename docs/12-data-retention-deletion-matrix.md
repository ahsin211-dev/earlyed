# 12 — Data Retention, Deletion & Export Matrix

Deletion avoids careless cascades that would destroy required financial, booking, or audit
records. Durations marked *(confirm)* are placeholders pending EarlyEd legal guidance
([risk R9](10-risk-register.md)).

## Account deletion workflow
1. User (or admin) creates a `deletion_requests` row (`status = 'requested'`).
2. **Soft-delete / grace period** (default 30 days, *confirm*): account
   `status = 'pending_deletion'`, sessions revoked, privileged access lost, profile hidden.
   Recoverable by support during this window.
3. **Purge job:** at `scheduled_purge_at`, an Edge Function anonymizes/deletes per the
   matrix below, sets `deletion_requests.status = 'completed'`, and writes an audit entry.
4. **Legal hold:** if the user has active bookings, unresolved disputes, or unsatisfied
   financial/legal obligations, purge is deferred and the retained categories are recorded.

## Deletion matrix

| Data | On account deletion | Reason | Retention | Implementation |
|------|--------------------|--------|-----------|----------------|
| Auth credentials (password hash) | Deleted immediately | No longer needed | — | Supabase Auth user delete |
| `profiles` PII (name, contact, image) | Anonymized | Preserve referential integrity of bookings/audit | Anonymized record kept | Replace with `deleted-user-{hash}`, null PII |
| `professional_profiles` sensitive fields | Deleted/anonymized | PII minimization | — | Null out; keep row shell if linked to bookings |
| Credential documents (files) | Deleted after grace | PII; no ongoing need unless legal hold | Grace 30d *(confirm)* | Storage object delete + metadata anonymize |
| `credentials` metadata | Anonymized | Verification history integrity | Per legal hold | Keep status/dates, strip identifiers |
| `bookings` | Retained (anonymized actor) | Financial/scheduling record | 7 years *(confirm)* | Keep row; link to anonymized profile |
| `applications` / `invitations` | Retained (anonymized) | Marketplace integrity | 2 years *(confirm)* | Anonymize |
| `messages` | Soft-deleted then purged | Privacy; keep thread integrity briefly | Grace then purge | `deleted_at` set; body redacted on purge |
| `subscriptions` / billing | Retained | Tax/accounting/legal | 7 years *(confirm)* | Never deleted on account delete |
| `stripe_events` | Retained | Financial reconciliation | 7 years *(confirm)* | Never deleted |
| `audit_logs` | Retained (immutable) | Compliance/forensics | Per policy *(confirm)* | Append-only; separate retention job |
| `notifications` | Deleted | Transient | — | Hard delete |
| `data_exports` | Deleted after download window | Contains PII snapshot | 7 days | Storage object expiry |

## Personal & organization data export
- **Personal export:** professional requests via `data_exports` (`scope = 'self'`); an Edge
  Function assembles profile, credentials metadata, applications, bookings, messages into a
  ZIP in the private `exports` bucket; download via short-lived signed URL; audit-logged.
- **Organization export:** org owner requests (`scope = 'organization'`) → org profile,
  members, jobs, bookings, subscription/invoice summary. Admins can request platform-wide
  exports (finance/admin scoped).

## Backups & recovery
- Supabase automated daily backups + point-in-time recovery (plan-dependent).
- Backups follow the same residency region as the primary DB.
- Deleted-account recovery is possible only within the grace window; after purge,
  restoration is not offered (documented in the privacy policy).
- Restore runbook in [deployment](15-deployment.md).
