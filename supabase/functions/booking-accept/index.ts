// booking-accept Edge Function.
// Verifies the caller from the JWT, then delegates to app.accept_booking which performs
// all authorization, eligibility, conflict, and idempotency checks atomically at the DB
// level. Conflict prevention is NOT done here in JS. See docs/06-booking-conflict-strategy.md.
import { json, preflight } from "../_shared/cors.ts";
import { getCallerUserId, serviceClient } from "../_shared/supabase.ts";
import { mapPostgresErrorToStatus } from "../_shared/errors.ts";

interface Body {
  shift_id: string;
  professional_id: string;
  application_id?: string;
  idempotency_key?: string;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return preflight();
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const callerId = await getCallerUserId(req);
  if (!callerId) return json({ error: "unauthorized" }, 401);

  let body: Body;
  try {
    body = await req.json();
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  if (!body.shift_id || !body.professional_id) {
    return json({ error: "missing_fields", detail: "shift_id and professional_id are required" }, 400);
  }

  // Idempotency key from header or body; the DB enforces single-use.
  const idempotencyKey = req.headers.get("x-idempotency-key") ?? body.idempotency_key ?? null;

  const db = serviceClient();
  const { data, error } = await db.rpc("accept_booking", {
    _shift: body.shift_id,
    _professional: body.professional_id,
    _actor: callerId,
    _application: body.application_id ?? null,
    _idempotency_key: idempotencyKey,
  });

  if (error) {
    const code = (error as { code?: string }).code;
    const status = mapPostgresErrorToStatus(code);
    return json({ error: "booking_failed", code, message: error.message }, status);
  }

  return json({ booking: data }, 201);
});
