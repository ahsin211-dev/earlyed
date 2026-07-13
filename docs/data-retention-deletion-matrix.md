# Data Retention and Deletion Matrix

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Account Deletion Workflow

1. User requests deletion → `deletion_requests` row (status: pending)
2. Grace period (default 30 days, configurable)
3. Email confirmation link
4. Edge Function `finalize_deletion`:
   - Anonymize or delete per matrix below
   - Revoke Supabase Auth session
   - Retain legal/business records

---

## Deletion Matrix

| Data Type | On Deletion Request | After Grace Period | Retained? | Reason | Duration |
|-----------|--------------------|--------------------|-----------|--------|----------|
| Profile PII (name, email, phone) | Mark pending | Anonymize | Partial | Audit linkage | Anonymized indefinitely |
| Professional biography, avatar | Pending | Delete | No | User content | — |
| Credential documents | Pending | Delete storage | No | User content | — |
| Credential metadata | Pending | Anonymize | Partial | Compliance proof | 7 years |
| Messages sent | Pending | Anonymize body | Partial | Org records | 2 years |
| Bookings (participant) | Pending | Keep; anonymize PII | Yes | Financial/dispute | 7 years |
| Invoices (Stripe) | N/A | Retain in Stripe | Yes | Tax law | Per Stripe/legal |
| Audit logs | N/A | Keep; anonymize actor where needed | Yes | Security/compliance | 7 years |
| stripe_events | N/A | Retain | Yes | Billing disputes | 7 years |
| Support cases | Pending | Anonymize | Partial | Quality | 3 years |
| Notification logs | Pending | Delete | No | Operational | — |
| Analytics (PostHog) | Request via PostHog | Delete/anonymize | No | User rights | — |

---

## Implementation Notes

- **No careless CASCADE** on bookings, audit_logs, or stripe_events
- Soft delete on `profiles.deleted_at` during grace period
- `account_status = 'pending_deletion'` blocks login
- Organization deletion: requires owner action; bookings must be resolved or transferred

---

## Data Export

User-initiated export includes:
- Profile and professional data
- Credentials metadata (not reviewer notes)
- Applications and bookings history
- Messages sent/received
- Notification preferences

Export delivered via private `data-exports` bucket; link expires in 72 hours.

---

## Legal Hold

`retention_until` on credentials and documents blocks deletion when hold active.

---

## Backup Retention

Supabase PITR: per plan (7 days Pro). Document restore procedure in deployment guide.

---

## Review

Legal/compliance must approve matrix before Phase 4 launch.
