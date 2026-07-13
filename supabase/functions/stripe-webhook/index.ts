/**
 * Stripe Webhook Handler — Proof of Concept
 *
 * Production requirements:
 * - Verify webhook signature (STRIPE_WEBHOOK_SECRET)
 * - Idempotent processing via stripe_events table
 * - Sync subscriptions table from verified events only
 * - Never trust client-provided subscription status
 */

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, stripe-signature",
};

interface StripeEvent {
  id: string;
  type: string;
  data: { object: Record<string, unknown> };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const signature = req.headers.get("stripe-signature");
  if (!signature) {
    return new Response(JSON.stringify({ error: "Missing stripe-signature" }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const webhookSecret = Deno.env.get("STRIPE_WEBHOOK_SECRET");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

  if (!webhookSecret || !supabaseUrl || !serviceRoleKey) {
    console.error("Missing required environment variables");
    return new Response(JSON.stringify({ error: "Server configuration error" }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const body = await req.text();

  // TODO Phase 3: Use Stripe SDK constructEvent(body, signature, webhookSecret)
  // For PoC, parse JSON directly — DO NOT use in production without verification
  let event: StripeEvent;
  try {
    event = JSON.parse(body) as StripeEvent;
  } catch {
    return new Response(JSON.stringify({ error: "Invalid payload" }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey);

  // Idempotency check
  const { data: existing } = await supabase
    .from("stripe_events")
    .select("id, status")
    .eq("stripe_event_id", event.id)
    .maybeSingle();

  if (existing) {
    return new Response(JSON.stringify({ received: true, duplicate: true }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  const { error: insertError } = await supabase.from("stripe_events").insert({
    stripe_event_id: event.id,
    event_type: event.type,
    payload: event,
    status: "processing",
  });

  if (insertError) {
    console.error("Failed to record event:", insertError);
    return new Response(JSON.stringify({ error: "Failed to record event" }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    await processStripeEvent(supabase, event);

    await supabase
      .from("stripe_events")
      .update({ status: "processed", processed_at: new Date().toISOString() })
      .eq("stripe_event_id", event.id);

    await supabase.from("audit_logs").insert({
      action: "stripe_webhook_processed",
      resource_type: "stripe_events",
      metadata: { event_id: event.id, event_type: event.type },
    });
  } catch (err) {
    const message = err instanceof Error ? err.message : "Unknown error";
    await supabase
      .from("stripe_events")
      .update({ status: "failed", error_message: message })
      .eq("stripe_event_id", event.id);

    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  return new Response(JSON.stringify({ received: true }), {
    status: 200,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
});

// deno-lint-ignore no-explicit-any
async function processStripeEvent(supabase: any, event: StripeEvent): Promise<void> {
  switch (event.type) {
    case "customer.subscription.created":
    case "customer.subscription.updated": {
      const sub = event.data.object;
      const orgId = (sub.metadata as Record<string, string>)?.organization_id;
      if (!orgId) throw new Error("Missing organization_id in subscription metadata");

      await supabase.from("subscriptions").upsert({
        organization_id: orgId,
        stripe_customer_id: sub.customer as string,
        stripe_subscription_id: sub.id as string,
        status: sub.status as string,
        plan_code: extractPlanCode(sub),
        current_period_start: tsToIso(sub.current_period_start as number),
        current_period_end: tsToIso(sub.current_period_end as number),
        trial_end: sub.trial_end ? tsToIso(sub.trial_end as number) : null,
        cancel_at_period_end: sub.cancel_at_period_end as boolean,
        updated_at: new Date().toISOString(),
      }, { onConflict: "organization_id" });
      break;
    }
    case "customer.subscription.deleted": {
      const sub = event.data.object;
      await supabase
        .from("subscriptions")
        .update({ status: "canceled", updated_at: new Date().toISOString() })
        .eq("stripe_subscription_id", sub.id as string);
      break;
    }
    case "invoice.payment_failed": {
      const invoice = event.data.object;
      const customerId = invoice.customer as string;
      await supabase
        .from("subscriptions")
        .update({ status: "past_due", updated_at: new Date().toISOString() })
        .eq("stripe_customer_id", customerId);
      break;
    }
    default:
      // Unhandled events recorded but not processed
      break;
  }
}

function extractPlanCode(sub: Record<string, unknown>): string | null {
  const items = sub.items as { data?: Array<{ price?: { lookup_key?: string } }> };
  return items?.data?.[0]?.price?.lookup_key ?? null;
}

function tsToIso(unix: number): string {
  return new Date(unix * 1000).toISOString();
}
