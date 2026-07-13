import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const ALLOWED_MIME_TYPES = ["application/pdf", "image/jpeg", "image/png"];
const MAX_FILE_SIZE = 10 * 1024 * 1024; // 10MB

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

    const { document_id } = await req.json();
    if (!document_id) {
      return jsonResponse({ error: "document_id required" }, 400);
    }

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );

    // Fetch document with access check via user's client (RLS applies)
    const { data: doc, error: docError } = await supabaseUser
      .from("credential_documents")
      .select("id, storage_path, mime_type, credential_id")
      .eq("id", document_id)
      .single();

    if (docError || !doc) {
      return jsonResponse({ error: "Document not found or access denied" }, 403);
    }

    if (!ALLOWED_MIME_TYPES.includes(doc.mime_type)) {
      return jsonResponse({ error: "Invalid document type" }, 400);
    }

    const ttlSeconds = 300;
    const { data: signedData, error: signError } = await supabaseAdmin.storage
      .from("credential-documents")
      .createSignedUrl(doc.storage_path, ttlSeconds);

    if (signError || !signedData?.signedUrl) {
      return jsonResponse({ error: "Failed to generate signed URL" }, 500);
    }

    // Audit log
    await supabaseAdmin.rpc("write_audit_log", {
      p_actor_id: user.id,
      p_action: "document.download",
      p_resource_type: "credential_document",
      p_resource_id: doc.id,
      p_metadata: { credential_id: doc.credential_id },
      p_ip_address: req.headers.get("x-forwarded-for")?.split(",")[0] ?? null,
      p_user_agent: req.headers.get("user-agent"),
    });

    return jsonResponse({
      signed_url: signedData.signedUrl,
      expires_at: new Date(Date.now() + ttlSeconds * 1000).toISOString(),
    });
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
