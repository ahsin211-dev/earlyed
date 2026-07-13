# Secure Credential Document Architecture

## Goals

- Private-by-default storage for identity and compliance documents.
- Strict access mediation for upload/download.
- Full auditability of document access and review actions.
- Ready for malware scanning and retention controls.

## Storage design

Option A (default): **Supabase Storage private buckets**  
Option B: **AWS S3 private bucket with presigned URLs**

Both options enforce:

- No public bucket/object ACLs.
- Object naming with UUID paths, never PII in filenames.
- Server-issued short-lived signed URLs.
- MIME type and size checks before upload completion.

## Metadata model

`credential_documents` stores:

- `id`, `credential_id`, `owner_profile_id`
- `storage_provider`, `bucket`, `object_path`
- `original_filename` (sanitized), `mime_type`, `byte_size`, `sha256`
- `scan_status` (`pending`, `clean`, `failed`, `quarantined`)
- `scan_vendor`, `scan_reference`
- `version_no`, `superseded_by_document_id`
- `created_at`, `deleted_at`, `retention_until`

## Upload workflow (server-authoritative)

1. Client requests upload intent from Edge Function.
2. Edge Function validates actor authorization + allowed credential type.
3. Edge Function issues constrained upload URL/token.
4. Client uploads file directly to private storage path.
5. Client confirms upload with metadata.
6. Backend validates file metadata, records hash/size/type, sets scan pending.
7. Scanner job updates scan status; non-clean files are quarantined.

## Download/access workflow

1. Client requests document access token.
2. Edge Function validates:
   - requester role + context (owner/reviewer/authorized org/admin)
   - account active status
   - retention/legal hold constraints
3. Function creates short-lived signed URL.
4. Access event written to `audit_logs`.

## Deletion and retention controls

- User-initiated delete requests become policy transitions, not immediate hard delete.
- If legal hold applies, mark `deletion_blocked_reason`.
- Background job enforces final deletion/anonymization when retention expires.

## RLS and backend enforcement split

- RLS protects metadata visibility.
- Signed URL issuance is only through server-side function.
- Direct object URL access is impossible without valid token.

## Security safeguards

- Extension + MIME + magic-byte verification.
- Size limits per document type.
- Virus/malware scanning integration point.
- Rate limiting for upload intent and download token endpoints.
- Watermarking capability (future optional) for sensitive reviewer exports.

## Phase 0 proof-of-concept criteria

1. Unauthorized actor cannot access another user credential document.
2. Signed URL expires as configured.
3. Quarantined file cannot be downloaded by normal users.
4. Access/download action appears in immutable audit log.
