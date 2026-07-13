// document-signed-url Edge Function.
// Mints short-lived signed URLs for private credential documents AFTER an authorization
// check. Private buckets are never publicly readable. See docs/07-secure-document-architecture.md.
import { json, preflight } from "../_shared/cors.ts";
import { getCallerUserId, serviceClient } from "../_shared/supabase.ts";

const TTL = parseInt(Deno.env.get("STORAGE_SIGNED_URL_TTL") ?? "60", 10);
const ALLOWED_MIME = ["application/pdf", "image/png", "image/jpeg", "image/webp"];
const MAX_BYTES = 15 * 1024 * 1024;

interface Body {
  action: "upload" | "download";
  credential_id: string;
  document_id?: string;   // required for download
  file_name?: string;     // required for upload
  mime_type?: string;     // required for upload
  size_bytes?: number;    // required for upload
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return preflight();
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const callerId = await getCallerUserId(req);
  if (!callerId) return json({ error: "unauthorized" }, 401);

  let body: Body;
  try { body = await req.json(); } catch { return json({ error: "invalid_json" }, 400); }
  if (!body.action || !body.credential_id) return json({ error: "missing_fields" }, 400);

  const db = serviceClient();

  // Load the credential + owner for authorization.
  const { data: cred, error: credErr } = await db
    .from("credentials")
    .select("id, owner_id")
    .eq("id", body.credential_id)
    .maybeSingle();
  if (credErr) return json({ error: "lookup_failed", message: credErr.message }, 500);
  if (!cred) return json({ error: "not_found" }, 404);

  const isOwner = cred.owner_id === callerId;

  // Reviewer/admin check via user_roles.
  const { data: roles } = await db.from("user_roles").select("role").eq("user_id", callerId);
  const roleSet = new Set((roles ?? []).map((r: { role: string }) => r.role));
  const isReviewer = roleSet.has("compliance_reviewer") || roleSet.has("platform_admin");

  if (body.action === "upload") {
    // Only the owner may upload their own credential documents.
    if (!isOwner) return json({ error: "forbidden" }, 403);
    if (!body.file_name || !body.mime_type || !body.size_bytes) {
      return json({ error: "missing_fields", detail: "file_name, mime_type, size_bytes required" }, 400);
    }
    if (!ALLOWED_MIME.includes(body.mime_type)) return json({ error: "unsupported_type" }, 422);
    if (body.size_bytes <= 0 || body.size_bytes > MAX_BYTES) return json({ error: "file_too_large" }, 422);

    const documentId = crypto.randomUUID();
    const objectPath = `${cred.owner_id}/${cred.id}/${documentId}-${body.file_name}`;

    // Record metadata (scan pending). Download stays blocked until scan_status = 'clean'.
    const { error: insErr } = await db.from("credential_documents").insert({
      id: documentId,
      credential_id: cred.id,
      storage_bucket: "credentials",
      storage_path: objectPath,
      file_name: body.file_name,
      mime_type: body.mime_type,
      size_bytes: body.size_bytes,
      scan_status: "pending",
      uploaded_by: callerId,
    });
    if (insErr) return json({ error: "record_failed", message: insErr.message }, 500);

    const { data: signed, error: signErr } = await db.storage
      .from("credentials")
      .createSignedUploadUrl(objectPath);
    if (signErr) return json({ error: "sign_failed", message: signErr.message }, 500);

    await db.from("audit_logs").insert({
      actor_id: callerId, action: "credential.document_upload_url",
      resource_type: "credential_document", resource_id: documentId,
    });

    return json({ document_id: documentId, path: objectPath, token: signed?.token, url: signed?.signedUrl }, 201);
  }

  // action === 'download'
  if (!isOwner && !isReviewer) return json({ error: "forbidden" }, 403);
  if (!body.document_id) return json({ error: "missing_fields", detail: "document_id required" }, 400);

  const { data: doc, error: docErr } = await db
    .from("credential_documents")
    .select("id, storage_bucket, storage_path, scan_status")
    .eq("id", body.document_id)
    .eq("credential_id", cred.id)
    .maybeSingle();
  if (docErr) return json({ error: "lookup_failed", message: docErr.message }, 500);
  if (!doc) return json({ error: "not_found" }, 404);
  if (doc.scan_status !== "clean") return json({ error: "not_available", detail: "document not scanned clean" }, 409);

  const { data: signed, error: signErr } = await db.storage
    .from(doc.storage_bucket)
    .createSignedUrl(doc.storage_path, TTL);
  if (signErr) return json({ error: "sign_failed", message: signErr.message }, 500);

  // Audit every credential document download with actor + resource.
  await db.from("audit_logs").insert({
    actor_id: callerId, action: "credential.document_download",
    resource_type: "credential_document", resource_id: doc.id,
    metadata: { by_reviewer: !isOwner },
  });

  return json({ url: signed?.signedUrl, expires_in: TTL }, 200);
});
