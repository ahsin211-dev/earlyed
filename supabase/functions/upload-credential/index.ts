import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const ALLOWED_MIME_TYPES = ["application/pdf", "image/jpeg", "image/png"];
const MAX_FILE_SIZE = 10 * 1024 * 1024;

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, {
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Headers": "authorization, content-type",
      },
    });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const supabaseUser = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: authHeader } } }
    );

    const { data: { user }, error: authError } = await supabaseUser.auth.getUser();
    if (authError || !user) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const formData = await req.formData();
    const file = formData.get("file") as File | null;
    const credentialId = formData.get("credential_id") as string | null;

    if (!file || !credentialId) {
      return jsonResponse({ error: "file and credential_id required" }, 400);
    }

    if (!ALLOWED_MIME_TYPES.includes(file.type)) {
      return jsonResponse({ error: "Invalid file type. Allowed: PDF, JPEG, PNG" }, 400);
    }

    if (file.size > MAX_FILE_SIZE) {
      return jsonResponse({ error: "File exceeds 10MB limit" }, 400);
    }

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );

    // Verify credential ownership via user client (RLS)
    const { data: credential, error: credError } = await supabaseUser
      .from("credentials")
      .select("id, professional_id, version")
      .eq("id", credentialId)
      .single();

    if (credError || !credential) {
      return jsonResponse({ error: "Credential not found or access denied" }, 403);
    }

    const documentId = crypto.randomUUID();
    const ext = file.name.split(".").pop()?.toLowerCase() ?? "bin";
    const storagePath = `${user.id}/${credentialId}/${documentId}_v${credential.version + 1}.${ext}`;

    const fileBuffer = await file.arrayBuffer();
    const hashBuffer = await crypto.subtle.digest("SHA-256", fileBuffer);
    const hashArray = Array.from(new Uint8Array(hashBuffer));
    const fileHash = hashArray.map((b) => b.toString(16).padStart(2, "0")).join("");

    const { error: uploadError } = await supabaseAdmin.storage
      .from("credential-documents")
      .upload(storagePath, fileBuffer, {
        contentType: file.type,
        upsert: false,
      });

    if (uploadError) {
      return jsonResponse({ error: "Upload failed" }, 500);
    }

    const { data: doc, error: insertError } = await supabaseAdmin
      .from("credential_documents")
      .insert({
        id: documentId,
        credential_id: credentialId,
        storage_path: storagePath,
        original_filename: file.name,
        mime_type: file.type,
        file_size_bytes: file.size,
        file_hash: fileHash,
        version: credential.version + 1,
        uploaded_by: user.id,
        scan_status: "pending",
      })
      .select()
      .single();

    if (insertError) {
      await supabaseAdmin.storage.from("credential-documents").remove([storagePath]);
      return jsonResponse({ error: "Failed to record document" }, 500);
    }

    await supabaseAdmin
      .from("credentials")
      .update({ status: "submitted", submitted_at: new Date().toISOString(), version: credential.version + 1 })
      .eq("id", credentialId);

    await supabaseAdmin.rpc("write_audit_log", {
      p_actor_id: user.id,
      p_action: "document.uploaded",
      p_resource_type: "credential_document",
      p_resource_id: documentId,
      p_metadata: { credential_id: credentialId, file_hash: fileHash },
    });

    return jsonResponse({ document_id: documentId, status: "submitted" }, 201);
  } catch (err) {
    return jsonResponse({ error: (err as Error).message }, 500);
  }
});

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": "*",
    },
  });
}
