# Secure Document Architecture — EarlyEd Technologies

## Overview

Credential documents (identity documents, working-with-children checks, first-aid certificates, qualifications, etc.) are highly sensitive. The architecture ensures:

- Documents are never stored publicly accessible.
- Access is granted only through server-side verification.
- Every document access is logged.
- URLs expire automatically.
- Files are validated before storage.

---

## Storage Architecture

### Supabase Storage Buckets

| Bucket | Access | Purpose |
|---|---|---|
| `credential-documents` | Private | Credential files (PDFs, images) |
| `profile-images` | Public | Professional and organisation profile photos |
| `message-attachments` | Private | Files sent in conversations |
| `data-exports` | Private | GDPR/privacy export packages (time-limited) |
| `org-logos` | Public | Organisation branding images |

### Bucket Policies

```sql
-- credential-documents: no public access whatsoever
-- Access is controlled entirely through Edge Functions that generate signed URLs

-- profile-images: public read (no sensitive information)
-- Upload restricted to authenticated owner via Storage policies

-- message-attachments: private; signed URL only; access restricted to conversation members
```

---

## Upload Flow

### Step 1: Request Upload Authorization

The client calls the `authorize-upload` Edge Function with:
- `bucket`: `credential-documents`
- `credential_id`: the credential this document belongs to
- `file_name`: original filename
- `file_size`: size in bytes (validated server-side)
- `mime_type`: declared MIME type (validated server-side)

The Edge Function:
1. Verifies the JWT — the user must own the credential.
2. Validates `file_size` ≤ 10MB.
3. Validates `mime_type` ∈ `['application/pdf', 'image/jpeg', 'image/png', 'image/webp']`.
4. Generates a storage path: `{credential_id}/{uuid4}-{sanitized_filename}`.
5. Creates a signed upload URL (Supabase Storage `createSignedUploadUrl`), valid for 300 seconds.
6. Records a pending `credential_documents` row (status: `pending_upload`).
7. Returns `{ signedUploadUrl, storagePath, documentId }`.

### Step 2: Client Uploads Directly to Storage

WeWeb uploads the file directly to Supabase Storage using the signed upload URL. This keeps the Edge Function out of the data path (no streaming through Deno), improving reliability.

### Step 3: Confirm Upload

After upload, the client calls `confirm-upload` Edge Function with `documentId`. The Edge Function:
1. Verifies the file exists in Storage.
2. Updates the `credential_documents` row from `pending_upload` to `uploaded`.
3. Updates the credential status to `submitted` if it was `draft`.
4. Writes an audit log entry.
5. Sends a notification to the compliance review queue.

---

## Download Flow (Signed URL Generation)

Only authorised users may access credential documents.

```
Client → Edge Function (generate-signed-url) → Verify JWT →
Check authorization (owns credential OR is reviewer/admin) →
Log access in audit_logs →
Supabase Storage createSignedUrl (max 900s) →
Return signed URL to client →
Client fetches document directly from Storage CDN
```

### Authorization Rules for Document Access

| Requestor | Condition |
|---|---|
| Professional | Must own the credential (`credentials.professional_id = auth.uid()`) |
| Compliance Reviewer | Has `compliance_reviewer` role (any credential in review queue) |
| Platform Admin | Has `platform_admin` role |
| Organisation | NOT permitted to download raw documents; can only see credential status |

### Edge Function: `generate-signed-url`

```typescript
// supabase/functions/generate-signed-url/index.ts
import { createClient } from '@supabase/supabase-js'
import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'

serve(async (req) => {
  const authHeader = req.headers.get('Authorization')
  if (!authHeader) {
    return new Response(JSON.stringify({ error: 'Unauthorized' }), { status: 401 })
  }

  // User client — respects RLS
  const supabaseUser = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_ANON_KEY')!,
    { global: { headers: { Authorization: authHeader } } }
  )

  // Admin client — used only after authorization check
  const supabaseAdmin = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
  )

  const { document_id } = await req.json()

  // Get the document record (RLS will deny if not owner/reviewer)
  const { data: doc, error } = await supabaseUser
    .from('credential_documents')
    .select('*, credentials!inner(professional_id)')
    .eq('id', document_id)
    .single()

  if (error || !doc) {
    return new Response(JSON.stringify({ error: 'Document not found or access denied' }), { status: 403 })
  }

  // Generate short-lived signed URL (15 minutes for sensitive documents)
  const { data: signedUrl, error: signedError } = await supabaseAdmin
    .storage
    .from('credential-documents')
    .createSignedUrl(doc.storage_path, 900) // 900 seconds = 15 minutes

  if (signedError || !signedUrl) {
    return new Response(JSON.stringify({ error: 'Failed to generate signed URL' }), { status: 500 })
  }

  // Log the access
  await supabaseAdmin.from('audit_logs').insert({
    actor_id: (await supabaseUser.auth.getUser()).data.user?.id,
    action: 'document_accessed',
    resource_type: 'credential_document',
    resource_id: document_id,
    metadata: { storage_path: doc.storage_path }
  })

  return new Response(JSON.stringify({ url: signedUrl.signedUrl, expires_in: 900 }), {
    status: 200,
    headers: { 'Content-Type': 'application/json' }
  })
})
```

---

## File Validation Rules

| Rule | Implementation |
|---|---|
| Maximum file size | 10MB — checked in Edge Function before issuing upload URL |
| Allowed MIME types | `application/pdf`, `image/jpeg`, `image/png`, `image/webp` |
| File extension validation | Extension must match declared MIME type |
| File name sanitisation | Strip path separators; replace special chars; max 100 chars |
| Duplicate upload prevention | New version creates a new `credential_documents` row; old versions retained for audit |

---

## Malware Scanning (Future Phase)

The architecture supports adding malware scanning without restructuring:

1. On upload confirmation, publish a message to a queue (Supabase `pg_notify` or external queue).
2. A worker function scans the file using ClamAV or a cloud scanning API.
3. If clean, mark `credential_documents.scan_status = 'clean'`.
4. If infected, mark `scan_status = 'threat_detected'`, disable the signed URL generation for this document, and alert admins.

Phase 1 documents are marked `scan_status = 'pending'`. The compliance reviewer UI displays this status and reviewers are instructed not to open files with pending scans in high-risk environments.

---

## Document Retention and Deletion

See `10-deletion-matrix.md` for full details.

Key rules:
- Professionals may delete own draft/rejected documents.
- Approved documents may be deleted by the professional with a 30-day soft-delete period.
- Documents linked to active or completed bookings are retained for 7 years minimum (legal requirement).
- Admin deletion is logged and requires a reason.
- Deleted documents are removed from Storage after the soft-delete period.
- Storage path is set to null in the database; metadata row is retained for audit purposes.
