# Secure Document Architecture

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Scope

Credential documents, identity files, background checks, message attachments, and export bundles require private storage with audited, least-privilege access.

---

## Storage Provider

**Primary:** Supabase Storage (in EarlyEd Supabase project)  
**Alternative path:** AWS S3 with IAM — documented for migration if scale/compliance requires

All buckets owned by EarlyEd account.

---

## Bucket Design

| Bucket | Visibility | Path Convention | Max Size |
|--------|------------|-----------------|----------|
| `credential-documents` | Private | `{professional_id}/{credential_id}/{version}/{filename}` | 10 MB |
| `message-attachments` | Private | `{conversation_id}/{message_id}/{filename}` | 5 MB |
| `profile-images` | Public* | `{user_id}/avatar.{ext}` | 2 MB |
| `org-logos` | Public | `{org_id}/logo.{ext}` | 2 MB |
| `data-exports` | Private | `{user_id}/{export_id}.zip` | 100 MB |

*Profile images: only non-sensitive avatars; no credential scans in public bucket.

---

## Upload Flow

```mermaid
sequenceDiagram
    participant U as User (WeWeb)
    participant EF as Edge Function
    participant ST as Supabase Storage
    participant DB as PostgreSQL

    U->>EF: POST /documents/upload-intent (credential_id, filename, mime, size)
    EF->>DB: Verify ownership + credential status allows upload
    EF->>DB: INSERT credential_documents (pending)
    EF->>ST: createSignedUploadUrl (short TTL, 60s)
    EF-->>U: signed upload URL + document_id
    U->>ST: PUT file (direct)
    ST-->>U: 200 OK
    U->>EF: POST /documents/upload-complete (document_id, checksum)
    EF->>ST: HEAD object (verify exists, size)
    EF->>DB: UPDATE document status = uploaded
    EF->>DB: INSERT audit_log (document_uploaded)
```

WeWeb never receives service-role key. Upload uses signed URL scoped to exact path.

---

## Download Flow

```mermaid
sequenceDiagram
    participant U as Reviewer/Owner
    participant EF as Edge Function
    participant ST as Storage
    participant DB as PostgreSQL

    U->>EF: POST /documents/download-url (document_id)
    EF->>DB: RLS-equivalent check (owner OR reviewer capability)
    EF->>DB: INSERT audit_log (document_download, ip, user_agent)
    EF->>ST: createSignedUrl (TTL 300s)
    EF-->>U: short-lived download URL
    U->>ST: GET file
```

Direct Storage URLs are never stored in client state long-term.

---

## Validation

### Client (WeWeb — UX)

- File type picker restriction
- Size preview

### Server (Edge Function — authoritative)

| Check | Rule |
|-------|------|
| MIME allowlist | `application/pdf`, `image/jpeg`, `image/png`, `image/webp` |
| Extension match | Must match MIME |
| Max size | Per bucket limit |
| Filename sanitize | Strip path traversal, UUID-based stored name |
| Virus scan hook | Queue field `scan_status: pending → clean | infected` |

Malware scanning: Phase 4 integration point (ClamAV Lambda or third-party API). Infected files quarantined; download blocked.

---

## PostgreSQL Metadata

`credential_documents` table:

| Column | Purpose |
|--------|---------|
| `storage_path` | Full bucket path |
| `original_filename` | Display only |
| `mime_type` | Validation record |
| `byte_size` | Quota enforcement |
| `file_hash` | SHA-256 integrity |
| `version` | Version history |
| `scan_status` | Malware scan state |
| `retention_until` | Legal hold / expiry |

Never store public URLs. Never expose `storage_path` to unauthorized clients.

---

## RLS & Storage Policies

PostgreSQL RLS on `credential_documents`:
- Professional: own credentials only
- Reviewer: `status IN ('submitted', 'under_review', 'approved', 'rejected')`
- Admin: capability-gated

Storage policies **deny direct client download** from private buckets:

```sql
-- credential-documents: INSERT only for authenticated on own path prefix
-- SELECT denied for authenticated (downloads via Edge Function with service role)
```

Alternative: Storage RLS with reviewer read on submitted docs — still audit downloads via Edge Function preferred for consistent logging.

---

## Version History

On re-upload:
1. Increment `credentials.version`
2. Insert new `credential_documents` row; mark previous `is_current = false`
3. Retain old versions per retention policy
4. Audit: `document_version_created`

---

## Deletion & Retention

| Event | Action |
|-------|--------|
| User deletes draft credential | Remove storage object + metadata |
| Approved credential superseded | Keep old version until retention period |
| Account deletion | See [Data Retention Matrix](../data-retention-deletion-matrix.md) |
| Legal hold | `retention_until` blocks deletion |

Deletion via Edge Function with service role + audit log.

---

## Audit Trail

Every sensitive document action logged:

| Action | Metadata |
|--------|----------|
| `document_upload_intent` | credential_id, mime, size |
| `document_upload_complete` | document_id, hash |
| `document_download` | document_id, IP, user_agent |
| `document_delete` | document_id, reason |
| `document_review_view` | reviewer_id, credential_id |

Users cannot read or delete audit logs.

---

## Encryption

| Layer | Method |
|-------|--------|
| At rest | Supabase/AWS default AES-256 |
| In transit | TLS 1.2+ |
| Client-side encryption | Not in v1 (consider for highly sensitive docs) |

---

## Proof of Concept

Implementation: `supabase/migrations/20260713000003_document_access_poc.sql`  
Edge Function stub: `supabase/functions/document-access/`

Tests:
- Professional can upload to own path
- Cross-user download denied at API layer
- Reviewer download creates audit entry
- Expired signed URL rejected

---

## WeWeb Integration

Reusable workflow:
1. Call upload-intent Edge Function
2. Upload to signed URL via WeWeb HTTP request
3. Call upload-complete
4. Display status from `credentials.status` — not from Storage

Document upload component from Stitch: drag-drop zone, status badges, renewal reminders table.

---

## Risks & Mitigations

| Risk | Mitigation |
|------|------------|
| Leaked signed URL | Short TTL; single-object scope |
| Path traversal | Server-generated paths only |
| Orphan files | Scheduled job reconciles Storage vs DB |
| Unauthorized bucket listing | No list permission for clients |
