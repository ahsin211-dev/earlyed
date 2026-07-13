// Stripe webhook handler.
// Security: verifies the signature, deduplicates by event id (idempotency ledger),
// and NEVER trusts subscription status reported by the frontend. All state changes are
// derived from verified Stripe events. See docs/08-stripe-architecture.md.
import Stripe from "npm:stripe@16";
import { serviceClient } from "../_shared/supabase.ts";

const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY")!, {
  apiVersion: "2024-06-20",
  httpClient: Stripe.createFetchHttpClient(),
});
const webhookSecret = Deno.env.get("STRIPE_WEBHOOK_SECRET")!;

function planFromPrice(priceId: string | undefined): string {
  const map: Record<string, string> = {
    [Deno.env.get("STRIPE_PRICE_STARTER_MONTHLY") ?? ""]: "starter",
    [Deno.env.get("STRIPE_PRICE_STARTER_ANNUAL") ?? ""]: "starter",
    [Deno.env.get("STRIPE_PRICE_GROWTH_MONTHLY") ?? ""]: "growth",
    [Deno.env.get("STRIPE_PRICE_GROWTH_ANNUAL") ?? ""]: "growth",
    [Deno.env.get("STRIPE_PRICE_ENTERPRISE_MONTHLY") ?? ""]: "enterprise",
    [Deno.env.get("STRIPE_PRICE_ENTERPRISE_ANNUAL") ?? ""]: "enterprise",
  };
  return (priceId && map[priceId]) || "starter";
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  const signature = req.headers.get("stripe-signature");
  const body = await req.text();
  if (!signature) return new Response("Missing signature", { status: 400 });

  // 1. Verify signature — reject forged/unsigned events.
  let event: Stripe.Event;
  try {
    event = await stripe.webhooks.constructEventAsync(body, signature, webhookSecret);
  } catch (err) {
    return new Response(`Invalid signature: ${(err as Error).message}`, { status: 400 });
  }

  const db = serviceClient();

  // 2. Idempotency: insert the event id; if it already exists, this is a replay -> 200 no-op.
  const { error: insertErr } = await db.from("stripe_events").insert({
    stripe_event_id: event.id,
    type: event.type,
    payload: event as unknown as Record<string, unknown>,
    status: "received",
  });
  if (insertErr) {
    // Unique violation => already processed. Anything else is a real error.
    if ((insertErr as { code?: string }).code === "23505") {
      return new Response(JSON.stringify({ received: true, duplicate: true }), { status: 200 });
    }
    return new Response(`Ledger error: ${insertErr.message}`, { status: 500 });
  }

  // 3. Apply the state change for handled event types.
  try {
    switch (event.type) {
      case "checkout.session.completed": {
        const s = event.data.object as Stripe.Checkout.Session;
        const orgId = s.metadata?.org_id ?? s.client_reference_id ?? null;
        if (orgId) {
          await db.from("subscriptions").upsert({
            org_id: orgId,
            stripe_customer_id: typeof s.customer === "string" ? s.customer : s.customer?.id,
            stripe_subscription_id: typeof s.subscription === "string" ? s.subscription : s.subscription?.id,
            status: "active",
          }, { onConflict: "org_id" });
        }
        break;
      }
      case "customer.subscription.created":
      case "customer.subscription.updated":
      case "customer.subscription.deleted": {
        const sub = event.data.object as Stripe.Subscription;
        const priceId = sub.items.data[0]?.price?.id;
        await db.from("subscriptions").update({
          status: event.type === "customer.subscription.deleted" ? "canceled" : sub.status,
          plan: planFromPrice(priceId),
          current_period_end: new Date(sub.current_period_end * 1000).toISOString(),
          cancel_at_period_end: sub.cancel_at_period_end,
          trial_end: sub.trial_end ? new Date(sub.trial_end * 1000).toISOString() : null,
        }).eq("stripe_subscription_id", sub.id);
        break;
      }
      case "invoice.payment_failed": {
        const inv = event.data.object as Stripe.Invoice;
        if (inv.subscription) {
          await db.from("subscriptions").update({ status: "past_due" })
            .eq("stripe_subscription_id", inv.subscription as string);
        }
        break;
      }
      case "invoice.paid": {
        const inv = event.data.object as Stripe.Invoice;
        if (inv.subscription) {
          await db.from("subscriptions").update({ status: "active" })
            .eq("stripe_subscription_id", inv.subscription as string);
        }
        break;
      }
      default:
        // Unhandled types are acknowledged; the ledger records receipt.
        break;
    }

    await db.from("stripe_events")
      .update({ status: "processed", processed_at: new Date().toISOString() })
      .eq("stripe_event_id", event.id);

    return new Response(JSON.stringify({ received: true }), { status: 200 });
  } catch (err) {
    await db.from("stripe_events")
      .update({ status: "error", error: (err as Error).message })
      .eq("stripe_event_id", event.id);
    // 500 lets Stripe retry; idempotency ledger prevents double application.
    return new Response(`Processing error: ${(err as Error).message}`, { status: 500 });
  }
});
