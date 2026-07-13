# 7. Secure Document Architecture

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Overview

Credential documents (identity, WWCC, qualifications, background checks) contain highly sensitive PII. They must never be publicly accessible or discoverable via direct storage URLs.

## Design Principles

1. **Private by default** — all credential buckets are private
2. **No permanent URLs in database** — store `storage_path` only
3. **Signed URLs with short TTL** — 5 minutes default
4. **Access via Edge Function** — validates authorization before signing
5. **Audit every download** — `audit_logs` entry per access
6. **Validate on upload** — type, size, malware-scan-ready
7. **Version history** — new upload creates new `credential_documents` row

## Storage Layout

```
credential-documents/          (PRIVATE bucket)
  {user_id}/
    {credential_id}/
      {document_id}_{version}.{ext}

profile-images/                (PUBLIC bucket with RLS)
  {user_id}/
    avatar.{ext}

message-attachments/           (PRIVATE bucket)
  {conversation_id}/
    {message_id}_{file_id}.{ext}

data-exports/                  (PRIVATE bucket)
  {user_id}/
    export_{export_id}.zip

org-logos/                     (PUBLIC bucket)
  {organization_id}/
    logo.{ext}
```

## Upload Flow

```mermaid
sequenceDiagram
    participant WW as WeWeb
    participant EF as upload-credential
    participant ST as Supabase Storage
    participant DB as PostgreSQL

    WW->>EF: POST {credential_id, file_base64, mime_type, filename}
    EF->>EF: Validate JWT (owner only)
    EF->>EF: Validate mime (pdf, jpg, png) + size (max 10MB)
    EF->>EF: Compute SHA-256 hash
    EF->>ST: Upload to private path
    EF->>DB: INSERT credential_documents
    EF->>DB: UPDATE credential status → submitted
    EF->>DB: INSERT audit_log (document.uploaded)
    EF-->>WW: {document_id, status}
```

### Upload Validation Rules

| Rule | Value |
|------|-------|
| Max file size | 10 MB |
| Allowed MIME types | `application/pdf`, `image/jpeg`, `image/png` |
| Filename sanitization | Strip path traversal; UUID-based storage name |
| Duplicate detection | SHA-256 hash compared to previous version |

## Download Flow

```mermaid
sequenceDiagram
    participant WW as WeWeb
    participant EF as get-signed-document-url
    participant ST as Supabase Storage
    participant DB as PostgreSQL

    WW->>EF: POST {document_id}
    EF->>EF: Validate JWT
    EF->>DB: Check access (owner OR compliance_reviewer OR platform_admin)
    EF->>DB: INSERT audit_log (document.download, ip, user_agent)
    EF->>ST: createSignedUrl(path, 300s)
    EF-->>WW: {signed_url, expires_at}
    WW->>ST: GET signed_url (browser)
```

### Access Matrix

| Actor | credential-documents | message-attachments | data-exports |
|-------|---------------------|---------------------|--------------|
| Document owner | ✅ | ✅ (participant) | ✅ |
| Compliance reviewer | ✅ (assigned queue) | 🔒 | 🔒 |
| Platform admin | ✅ (audited) | 🛡 (legal) | 🔒 |
| Org member | 🔒 | ✅ (participant) | 🔒 |
| Anonymous | 🔒 | 🔒 | 🔒 |

## Malware Scanning (Ready Architecture)

Phase 1: Upload validation only.  
Phase 4: Integrate scanning service.

```sql
ALTER TABLE credential_documents
  ADD COLUMN scan_status text DEFAULT 'pending'
    CHECK (scan_status IN ('pending', 'clean', 'infected', 'error'));
```

Edge Function workflow:
1. Upload to `quarantine/` prefix
2. Trigger scan (ClamAV Lambda, VirusTotal API, or similar)
3. On `clean`: move to final path, set `scan_status = 'clean'`
4. On `infected`: delete file, notify user, audit log

## Credential Lifecycle

```mermaid
stateDiagram-v2
    [*] --> draft
    draft --> submitted: User submits
    submitted --> under_review: Reviewer picks up
    under_review --> approved: Approve
    under_review --> rejected: Reject with reason
    approved --> expired: Past expiry_date
    approved --> renewal_required: Within 30 days of expiry
    renewal_required --> submitted: New document uploaded
    rejected --> submitted: Re-upload
```

## Expiry Notifications

Scheduled Edge Function (`credential-expiry-check`) runs daily:

1. Query credentials where `expiry_date` within 30/14/7/1 days
2. Create in-app + email notifications (respect preferences)
3. Update status to `renewal_required` at 30 days
4. Update status to `expired` on expiry date
5. Idempotent via `notification_deliveries` unique (event + credential + channel)

## Retention & Deletion

See [`docs/data-retention/deletion-matrix.md`](../data-retention/deletion-matrix.md).

| Event | Document handling |
|-------|-------------------|
| Credential rejected | Retain 90 days, then delete file |
| Account deletion request | Retain per legal hold; anonymize metadata |
| Approved credential expired | Retain 7 years (regulatory assumption — confirm) |
| User requests document delete | Soft-delete metadata; file deleted after retention |

## Security Checklist

- [ ] Storage buckets are private (no public credential bucket)
- [ ] RLS on `storage.objects` for all buckets
- [ ] No `storage_path` exposed in public API responses
- [ ] Signed URL TTL ≤ 5 minutes
- [ ] Every download logged in `audit_logs`
- [ ] Upload validates MIME via magic bytes, not just extension
- [ ] Service role key only in Edge Functions
- [ ] CORS restricted on Storage API
- [ ] Penetration test: direct URL access without signature fails

## Proof of Concept

- Edge Function: `supabase/functions/get-signed-document-url/`
- Edge Function: `supabase/functions/upload-credential/`
- Migration: `credential_documents` table in `00002_core_tables.sql`

## Open Questions

1. Required retention period for WWCC/background checks under Australian state law?
2. Third-party malware scanning vendor preference?
3. Should reviewers download watermarked copies?
