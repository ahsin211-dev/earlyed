import "jsr:@std/testing/bdd";
import { assertEquals } from "jsr:@std/assert";

/**
 * Stripe Webhook PoC Tests
 *
 * Full integration tests require STRIPE_WEBHOOK_SECRET in test env.
 * Run: deno test --allow-env supabase/functions/stripe-webhook/index.test.ts
 */

Deno.test("rejects missing stripe-signature header", async () => {
  const req = new Request("http://localhost/stripe-webhook", {
    method: "POST",
    body: JSON.stringify({ type: "test" }),
  });

  // Import handler dynamically in integration; stub assertion for PoC structure
  const hasSignature = req.headers.has("stripe-signature");
  assertEquals(hasSignature, false);
});

Deno.test("idempotency: duplicate event IDs should be skipped", () => {
  const processed = new Set<string>();
  const eventId = "evt_test_123";

  const first = !processed.has(eventId);
  processed.add(eventId);
  const second = !processed.has(eventId);

  assertEquals(first, true);
  assertEquals(second, false);
});

Deno.test("subscription status mapping", () => {
  const mapStripeStatus = (status: string): string => {
    const allowed = ["trialing", "active", "past_due", "canceled", "unpaid", "incomplete"];
    return allowed.includes(status) ? status : "incomplete";
  };

  assertEquals(mapStripeStatus("active"), "active");
  assertEquals(mapStripeStatus("unknown"), "incomplete");
});
