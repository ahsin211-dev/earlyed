# Data Deletion and Retention Matrix — EarlyEd Technologies

## Legal Context (Australian)

Australia's Privacy Act 1988 and the Australian Privacy Principles (APPs) govern data retention and deletion. Specific retention obligations relevant to childcare include:

- Employee/contractor records: 7 years under the Fair Work Act
- Financial records: 5–7 years under tax law
- Working-with-children documentation: retained for the period of employment and typically 7 years after
- Audit logs supporting legal proceedings: until proceedings are concluded

**This matrix must be reviewed by EarlyEd's legal counsel before production deployment.**

---

## Deletion Request Workflow

1. User submits deletion request (via settings page → Edge Function)
2. System checks for legal holds (active bookings, unresolved disputes, financial records)
3. If legal hold exists → status = `legal_hold`; user notified with reason
4. If no hold → status = `approved`; soft-delete period begins (30 days)
5. During soft-delete: account deactivated; user can cancel request
6. After 30 days: anonymization/deletion process runs
7. Status = `completed`; confirmation email sent

---

## Data Categories and Retention

### User Account Data

| Data | On Deletion Request | After 30-Day Soft-Delete | Legal Hold Exception |
|---|---|---|---|
| `profiles.email` | Deactivate account | Anonymize to `deleted-{uuid}@earlyed.invalid` | No |
| `profiles.full_name` | Retain (soft-delete) | Anonymize to `Deleted User` | No |
| `profiles.phone` | Retain (soft-delete) | NULL | No |
| `profiles.avatar_url` | Retain (soft-delete) | NULL; delete Storage file | No |
| `profiles.suspended_at/reason` | Retain | Retain (audit necessity) | Yes — permanent |
| `profiles.terms_accepted_at` | Retain | Retain | Yes — legal consent record |
| `user_roles` | Deactivate (revoke) | Delete | No |
| `auth.users` (Supabase) | Retain (soft-delete) | Delete from auth.users | No |

### Professional Profile Data

| Data | On Deletion Request | After Soft-Delete | Legal Hold |
|---|---|---|---|
| `professional_profiles` (non-identifying) | Retain (soft-delete) | Anonymize in place | No |
| `professional_profiles.bio, location` | Retain | NULL | No |
| `professional_skills` | Retain | Delete | No |
| `professional_languages` | Retain | Delete | No |
| `professional_references` | Retain | Delete | No |
| `availability_rules/exceptions` | Retain | Delete | No |

### Credentials and Documents

| Data | On Deletion Request | After Soft-Delete | Legal Hold |
|---|---|---|---|
| `credentials` (metadata) | Retain (soft-delete) | Anonymize professional_id | **Yes — 7 years** |
| `credential_documents` (Storage files) | Soft-delete flag | Delete from Storage after 7 years | **Yes — 7 years** |
| `verification_reviews` | Retain | Retain (anonymized) | **Yes — 7 years** |

### Jobs, Applications, and Bookings

| Data | On Deletion Request | After Soft-Delete | Legal Hold |
|---|---|---|---|
| `applications` | Retain | Anonymize professional_id | **Yes — 7 years** |
| `bookings` | Retain | Anonymize professional_id | **Yes — 7 years** |
| `bookings` (financial fields) | Retain | **Retain with legal hold** | **Yes — 7 years** |
| `shifts`, `jobs` | Retain | Retain (org-owned data) | **Yes — 7 years** |
| `invitations` | Retain | Anonymize professional_id | No |

### Messaging

| Data | On Deletion Request | After Soft-Delete | Legal Hold |
|---|---|---|---|
| `messages` | Soft-delete user messages (body = null) | Remove from conversation display | No |
| `conversation_members` | Remove user from conversations | Delete row | No |
| `message_attachments` | Delete Storage file | Delete metadata row | No |

### Billing and Financial

| Data | On Deletion Request | After Soft-Delete | Legal Hold |
|---|---|---|---|
| `subscriptions` | Retain | **Retain — 7 years** | **Yes — 7 years** |
| `stripe_events` | Retain | **Retain — 7 years** | **Yes — 7 years** |
| Stripe customer data | Initiate Stripe account closure | Stripe manages per their policy | Stripe retains per their policy |

### Audit Logs

| Data | On Deletion Request | After Soft-Delete | Legal Hold |
|---|---|---|---|
| `audit_logs` (actor = deleted user) | Retain | **Retain — 7 years** | **Yes — permanent** |
| `audit_logs.actor_id` | Retain (NULL after anonymization) | Retain with actor_id NULLed | Yes |

### Administrative

| Data | On Deletion Request | After Soft-Delete | Legal Hold |
|---|---|---|---|
| `deletion_requests` | Retain | **Retain permanently** | Yes — permanent |
| `support_cases` | Retain | Anonymize reporter_id | **Yes — 7 years** |
| `data_exports` | Retain | Delete Storage file after expiry | No |

---

## Anonymization vs Deletion

**Anonymize** (preferred for legally retained records):
- Replace identifying fields with generic values
- NULL contact information
- Replace user_id foreign keys with a `deleted_user` sentinel UUID
- Retain aggregate/statistical fields intact for reporting

**Delete**:
- Remove row entirely (and Storage file if applicable)
- Used for data with no legal retention requirement
- Cascading DELETE handled by PostgreSQL FK constraints

---

## Implementation

The deletion process runs as a scheduled Edge Function:

```typescript
// Pseudo-code for deletion processor
async function processDeletionRequests() {
  const cutoffDate = new Date()
  cutoffDate.setDate(cutoffDate.getDate() - 30) // 30-day soft-delete period

  const { data: requests } = await supabase
    .from('deletion_requests')
    .select('*')
    .eq('status', 'approved')
    .lt('requested_at', cutoffDate.toISOString())

  for (const request of requests) {
    if (await hasLegalHold(request.user_id)) {
      await updateDeletionStatus(request.id, 'legal_hold')
      continue
    }
    await anonymizeUser(request.user_id)
    await deleteNonRetainedData(request.user_id)
    await deleteStorageFiles(request.user_id)
    await updateDeletionStatus(request.id, 'completed')
    await logDeletion(request.user_id)
  }
}
```

---

## Backup Retention

| Backup Type | Retention Period |
|---|---|
| Supabase daily backups (Pro plan) | 7 days (point-in-time recovery) |
| Weekly exports (pg_dump) | 90 days |
| Monthly archives | 7 years (financial and audit records) |

Backup restoration must be tested quarterly. See deployment runbook for restore procedure.

---

## Data Export (GDPR-Style)

Users may request a personal data export. The export includes:

- Profile information
- Professional profile data
- Credentials (metadata, not documents)
- Applications
- Bookings
- Notification preferences
- Saved searches
- Conversation list (not message bodies — privacy of other parties)

Export is generated as a JSON file and stored in the `data-exports` private bucket with a 7-day signed URL. The link is emailed to the user.

Export requests are rate-limited to one per 30 days per user.
