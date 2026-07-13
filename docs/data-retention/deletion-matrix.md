# Data Retention and Deletion Matrix

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

> **Legal review required** before production. Retention periods below are engineering assumptions for Australian early childhood workforce context.

## Deletion Action Types

| Action | Description |
|--------|-------------|
| **Immediate delete** | Row and files removed |
| **Soft delete** | `deleted_at` set; hidden from app |
| **Anonymize** | PII replaced; record retained |
| **Retain** | No deletion; legal/business hold |

## Matrix

| Data Type | On User Request | On Account Suspension | On Org Closure | Retention Period | Legal/Business Reason | Implementation |
|-----------|-----------------|----------------------|----------------|------------------|----------------------|----------------|
| `profiles.email` | Anonymize | Retain | Anonymize | Until deletion + 30d grace | Account recovery | `deleted_at` + batch job |
| `profiles` PII (name, phone) | Anonymize | Retain | Anonymize | 30d grace → anonymize | GDPR-style rights | `anonymize_profile()` |
| `professional_profiles` public fields | Anonymize | Retain | N/A | 30d grace | User rights | Anonymize bio, clear location |
| `professional_profiles` private fields | Delete | Retain | N/A | 30d grace | Minimize PII | Null private columns |
| `profile-images` | Delete file | Retain | Delete | Immediate on final deletion | User rights | Storage delete |
| `credentials` metadata | Retain* | Retain | Retain | 7 years* | Regulatory compliance | Status → archived |
| `credential-documents` files | Retain* | Retain | Retain | 7 years* | WWCC/check evidence | Storage retain |
| `organizations` billing records | Retain | Retain | Retain | 7 years | Tax law | No cascade delete |
| `subscriptions` / Stripe refs | Retain | Retain | Retain | 7 years | Financial records | Anonymize contact only |
| `stripe_events` | Retain | Retain | Retain | 7 years | Audit/dispute | No user delete |
| `jobs` / `shifts` | Anonymize poster | Retain | Retain | 3 years | Business analytics | Keep aggregates |
| `applications` | Anonymize | Retain | Retain | 3 years | Dispute resolution | Null professional ref |
| `bookings` | Anonymize | Retain | Retain | 7 years | Employment/financial | Keep times, rates |
| `messages` content | Soft delete | Retain | Retain | 2 years | Dispute/moderation | `deleted_at` on content |
| `message_attachments` | Delete file | Retain | Retain | 2 years | Storage minimization | Storage lifecycle |
| `notifications` | Delete | Retain | N/A | 90 days | Operational | TTL job |
| `audit_logs` | **Retain** | Retain | Retain | 7 years | Security/compliance | Immutable |
| `deletion_requests` | Retain | Retain | Retain | 7 years | Proof of compliance | Immutable |
| `data_exports` | Delete file | N/A | N/A | 7 days TTL | Security | Storage expiry |
| `support_cases` | Anonymize | Retain | Retain | 3 years | Support quality | Redact PII |

\*Credential retention period subject to legal confirmation per Australian state.

## Account Deletion Workflow

```mermaid
stateDiagram-v2
    [*] --> active
    active --> deletion_requested: User requests deletion
    deletion_requested --> grace_period: 30-day grace
    grace_period --> active: User cancels
    grace_period --> export_offered: Generate data export
    export_offered --> anonymizing: Grace ends
    anonymizing --> deleted: Final state
    deleted --> [*]
```

### Steps

1. User submits deletion request → `deletion_requests` row
2. Account status → `pending_deletion`
3. Email confirmation required
4. 30-day grace period (user can log in and cancel)
5. Offer data export via `export-user-data` Edge Function
6. On grace end: run `execute_account_deletion(user_id)`
7. Anonymize/delete per matrix above
8. Revoke all sessions
9. Audit log: `account.deleted`

## Organization Closure

1. Org owner requests closure or admin action
2. Cancel active subscriptions (Stripe)
3. Complete or cancel open bookings
4. Soft-delete organization (`deleted_at`)
5. Remove team member access
6. Retain financial and booking records per matrix
7. Anonymize org PII after retention period

## Backup Retention

| Backup Type | Retention | Notes |
|-------------|-----------|-------|
| Supabase PITR | 7 days (Pro) | Point-in-time recovery |
| Daily logical backup | 30 days | `pg_dump` to secure storage |
| Audit log archive | 7 years | Cold storage export |

## Deleted Account Recovery Policy

- **Within 30-day grace:** Full account restoration on user request
- **After grace:** No recovery; anonymization may be irreversible
- **Legal hold:** Deletion suspended if active investigation

## Implementation Functions

```sql
-- Scheduled daily
process_deletion_requests()  -- grace period expired
purge_expired_exports()      -- data_exports past TTL
purge_old_notifications()    -- 90-day TTL
anonymize_expired_credentials()  -- per legal schedule
```

## Cascading Delete Policy

**Do not** use `ON DELETE CASCADE` from `profiles` to:
- `bookings`
- `audit_logs`
- `stripe_events`
- `subscriptions`

Use soft-delete and anonymization instead.

## Open Questions for Legal

1. WWCC document retention period by state?
2. Background check retention after professional leaves platform?
3. Can organizations export professional credentials after booking ends?
4. Messaging retention for workplace disputes?
