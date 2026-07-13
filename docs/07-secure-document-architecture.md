# 07 — Secure Document Architecture (Proof of Concept)

Credential documents and message attachments contain sensitive personal information. They
must never be publicly accessible.

## Storage layout

Private Supabase Storage buckets (public read **disabled**):

| Bucket | Contents | Path convention |
|--------|----------|-----------------|
| `credentials` | Identity, work-right, qualifications, checks | `{owner_id}/{credential_id}/{document_id}-{filename}` |
| `message-attachments` | Files shared in conversations | `{conversation_id}/{message_id}/{filename}` |
| `org-logos-private` | Org logos pending moderation | `{org_id}/{filename}` |
| `exports` | Generated data exports | `{requester_id}/{export_id}.zip` |

Metadata (path, checksum, size, mime, scan status) is stored in DB rows
(`credential_documents`, `message_attachments`, `data_exports`) protected by RLS. The
storage path is never exposed unless the caller passes the authorization check.

## Access flow (signed URLs only)

1. **Upload:** WeWeb requests an upload target. The `document-signed-url` Edge Function
   (`action=upload`) verifies the caller owns the credential (or is a conversation member),
   validates declared `mime`/`size` against an allowlist, inserts a
   `credential_documents` row with `scan_status = 'pending'`, and returns a short-lived
   signed **upload** URL (TTL ≤ 5 min). WeWeb uploads directly to storage.
2. **Malware scan (ready):** an async worker (or storage webhook) scans the object and
   sets `scan_status = 'clean' | 'infected'`. Infected files are quarantined/deleted and
   the owner notified. Download is blocked unless `scan_status = 'clean'`.
3. **Download:** WeWeb requests access. The Edge Function (`action=download`) checks
   authorization — the **owner**, an **approved reviewer**, or a **platform admin** — via
   the same predicates as `credentials` RLS, then mints a short-lived signed **download**
   URL (TTL ≤ 60 s) and writes a `credential.document_download` audit-log entry.

No download URL is ever persisted or embedded in a page; every access mints a fresh,
expiring URL after an authorization check.

## Validation rules

- **File type allowlist:** `application/pdf`, `image/png`, `image/jpeg`, `image/webp`.
- **Size limit:** ≤ 15 MB per document (configurable per credential type).
- **Filename sanitization:** server-generated object key; original name stored as
  metadata only.
- **Checksum:** SHA-256 recorded on upload to detect tampering and dedupe versions.

## Versioning, retention, deletion

- New uploads for the same credential create a **new** `credential_documents` row
  (`version` incremented); prior versions retained for audit until retention elapses.
- Deletion is a **request** that soft-marks the row, then a scheduled job removes the
  storage object and anonymizes metadata per the
  [deletion matrix](12-data-retention-deletion-matrix.md). Documents tied to an active
  legal/booking obligation are retained for the mandated period.
- Every download, deletion, and version change is audit-logged with actor, resource, and
  timestamp.

## Threats mitigated

| Threat | Mitigation |
|--------|-----------|
| Direct public URL guessing | Private buckets; no public objects |
| Leaked/persisted signed URL reuse | TTL ≤ 60 s; fresh per access |
| Reviewer over-reach | RLS + audit on every reviewer download |
| Malicious upload | Type/size allowlist + malware-scan gate before download |
| Cross-tenant access | Path scoped by owner/conversation + Edge authz re-check |
| Tampering | SHA-256 checksum + immutable audit trail |
