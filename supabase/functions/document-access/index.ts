/**
 * Document Access Edge Function — Proof of Concept
 *
 * Endpoints:
 * POST /document-access/upload-intent
 * POST /document-access/upload-complete
 * POST /document-access/download-url
 */

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const ALLOWED_MIME_TYPES = ["application/pdf", "image/jpeg", "image/png", "image/webp"];
const MAX_FILE_SIZE = 10 * 1024 * 1024; // 10 MB

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return jsonResponse({ error: "Unauthorized" }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });

  const { data: { user }, error: authError } = await userClient.auth.getUser();
  if (authError || !user) {
    return jsonResponse({ error: "Unauthorized" }, 401);
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey);
  const url = new URL(req.url);
  const action = url.pathname.split("/").pop();

  try {
    switch (action) {
      case "upload-intent":
        return await handleUploadIntent(userClient, adminClient, user.id, req);
      case "upload-complete":
        return await handleUploadComplete(userClient, adminClient, user.id, req);
      case "download-url":
        return await handleDownloadUrl(userClient, adminClient, user.id, req);
      default:
        return jsonResponse({ error: "Not found" }, 404);
    }
  } catch (err) {
    const message = err instanceof Error ? err.message : "Internal error";
    return jsonResponse({ error: message }, 500);
  }
});

async function handleUploadIntent(
  userClient: ReturnType<typeof createClient>,
  adminClient: ReturnType<typeof createClient>,
  userId: string,
  req: Request,
) {
  const { credential_id, filename, mime_type, byte_size } = await req.json();

  if (!credential_id || !filename || !mime_type || !byte_size) {
    return jsonResponse({ error: "Missing required fields" }, 400);
  }

  if (!ALLOWED_MIME_TYPES.includes(mime_type)) {
    return jsonResponse({ error: "File type not allowed" }, 400);
  }

  if (byte_size > MAX_FILE_SIZE) {
    return jsonResponse({ error: "File too large" }, 400);
  }

  // Verify ownership via RLS
  const { data: credential, error } = await userClient
    .from("credentials")
    .select("id, professional_id, professional_profiles!inner(user_id)")
    .eq("id", credential_id)
    .single();

  if (error || !credential) {
    return jsonResponse({ error: "Credential not found or access denied" }, 403);
  }

  const prof = credential.professional_profiles as { user_id: string };
  if (prof.user_id !== userId) {
    return jsonResponse({ error: "Access denied" }, 403);
  }

  const safeName = `${crypto.randomUUID()}.${filename.split(".").pop()}`;
  const storagePath = `${credential.professional_id}/${credential_id}/${safeName}`;

  const { data: doc, error: docError } = await userClient
    .from("credential_documents")
    .insert({
      credential_id,
      storage_path: storagePath,
      original_filename: filename,
      mime_type,
      byte_size,
      scan_status: "pending",
    })
    .select("id")
    .single();

  if (docError) {
    return jsonResponse({ error: docError.message }, 500);
  }

  const { data: signed, error: signError } = await adminClient.storage
    .from("credential-documents")
    .createSignedUploadUrl(storagePath, { upsert: false });

  if (signError) {
    return jsonResponse({ error: signError.message }, 500);
  }

  await adminClient.from("audit_logs").insert({
    actor_id: userId,
    action: "document_upload_intent",
    resource_type: "credential_documents",
    resource_id: doc.id,
    metadata: { credential_id, mime_type, byte_size },
  });

  return jsonResponse({
    document_id: doc.id,
    upload_url: signed.signedUrl,
    path: storagePath,
    expires_in: 60,
  });
}

async function handleUploadComplete(
  userClient: ReturnType<typeof createClient>,
  adminClient: ReturnType<typeof createClient>,
  userId: string,
  req: Request,
) {
  const { document_id, file_hash } = await req.json();

  const { data: doc, error } = await userClient
    .from("credential_documents")
    .select("id, storage_path, credential_id")
    .eq("id", document_id)
    .single();

  if (error || !doc) {
    return jsonResponse({ error: "Document not found" }, 404);
  }

  await userClient
    .from("credential_documents")
    .update({ file_hash, scan_status: "pending" })
    .eq("id", document_id);

  await adminClient.from("audit_logs").insert({
    actor_id: userId,
    action: "document_upload_complete",
    resource_type: "credential_documents",
    resource_id: document_id,
    metadata: { file_hash },
  });

  return jsonResponse({ success: true });
}

async function handleDownloadUrl(
  userClient: ReturnType<typeof createClient>,
  adminClient: ReturnType<typeof createClient>,
  userId: string,
  req: Request,
) {
  const { document_id } = await req.json();

  // RLS check via user client
  const { data: doc, error } = await userClient
    .from("credential_documents")
    .select("id, storage_path")
    .eq("id", document_id)
    .single();

  if (error || !doc) {
    return jsonResponse({ error: "Access denied" }, 403);
  }

  const { data: signed, error: signError } = await adminClient.storage
    .from("credential-documents")
    .createSignedUrl(doc.storage_path, 300);

  if (signError) {
    return jsonResponse({ error: signError.message }, 500);
  }

  await adminClient.from("audit_logs").insert({
    actor_id: userId,
    action: "document_download",
    resource_type: "credential_documents",
    resource_id: document_id,
    metadata: {},
  });

  return jsonResponse({
    download_url: signed.signedUrl,
    expires_in: 300,
  });
}

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
