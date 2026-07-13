import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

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

    const { shift_id, professional_id, idempotency_key } = await req.json();

    if (!shift_id || !professional_id || !idempotency_key) {
      return jsonResponse({ error: "shift_id, professional_id, and idempotency_key required" }, 400);
    }

    // Verify caller is org member with booking permission
    const { data: shift } = await supabaseUser
      .from("shifts")
      .select("id, job_id, jobs(organization_id)")
      .eq("id", shift_id)
      .single();

    if (!shift) {
      return jsonResponse({ error: "Shift not found" }, 404);
    }

    const orgId = (shift as { jobs: { organization_id: string } }).jobs.organization_id;

    const { data: membership } = await supabaseUser
      .from("organization_members")
      .select("role")
      .eq("organization_id", orgId)
      .eq("user_id", user.id)
      .single();

    if (!membership || !["owner", "manager", "scheduler"].includes(membership.role)) {
      return jsonResponse({ error: "Insufficient permissions" }, 403);
    }

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );

    const { data: booking, error: bookingError } = await supabaseAdmin.rpc(
      "create_booking_secure",
      {
        p_shift_id: shift_id,
        p_professional_id: professional_id,
        p_confirmed_by: user.id,
        p_idempotency_key: idempotency_key,
        p_require_verified: true,
      }
    );

    if (bookingError) {
      const code = bookingError.message;
      const statusMap: Record<string, number> = {
        SHIFT_NOT_FOUND: 404,
        SHIFT_FULL: 409,
        SHIFT_NOT_BOOKABLE: 409,
        PROFESSIONAL_SUSPENDED: 403,
        PROFESSIONAL_UNVERIFIED: 403,
        CREDENTIALS_MISSING: 403,
        PROFESSIONAL_UNAVAILABLE: 409,
        BOOKING_OVERLAP: 409,
        DUPLICATE_BOOKING: 409,
      };

      const status = Object.entries(statusMap).find(([k]) => code.includes(k))?.[1] ?? 500;
      return jsonResponse({ error: code }, status);
    }

    return jsonResponse({ booking }, 201);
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
