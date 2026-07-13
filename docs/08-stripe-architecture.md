# 08 — Stripe Subscription Architecture (Proof of Concept)

Organizations subscribe to plans. **Subscription state in PostgreSQL is the projection of
verified Stripe webhook events** — the frontend never reports or is trusted for billing
status.

## Objects & mapping

| Stripe object | PostgreSQL |
|---------------|-----------|
| Customer | `subscriptions.stripe_customer_id` (one per org) |
| Subscription | `subscriptions` row (`stripe_subscription_id`, `status`, `plan`, `current_period_end`, `cancel_at_period_end`, `trial_end`) |
| Price / Product | `plan` enum + `stripe_price_id`; feature entitlements derived from `plan` |
| Event | `stripe_events` (idempotency ledger, unique `stripe_event_id`) |

Plans (`plan` enum): `trial`, `starter`, `growth`, `enterprise`. Billing intervals monthly
and annual map to distinct `stripe_price_id`s per plan.

## Flows

### Checkout (subscribe / upgrade / downgrade)
1. Authorized **org owner** calls `create-checkout-session` Edge Function with the target
   `stripe_price_id`.
2. Edge Function verifies the caller is the org owner, looks up/creates the Stripe
   customer, and creates a **Checkout Session** server-side. Prices are chosen server-side
   from an allowlist — **client-supplied prices are ignored**.
3. Returns the session URL; WeWeb redirects. On completion Stripe fires webhooks that
   update `subscriptions`.

### Customer Portal (manage / cancel / update card / view invoices)
`create-billing-portal` Edge Function verifies org-owner authorization and returns a
Billing Portal session URL. Plan changes, cancellations, and invoice history are handled
by Stripe and reflected back via webhooks.

### Webhook processing (`stripe-webhook` Edge Function)
Every inbound event:
1. **Verify signature** with `STRIPE_WEBHOOK_SECRET` (`stripe.webhooks.constructEvent`).
   Reject (400) if invalid.
2. **Idempotency:** `INSERT INTO stripe_events (stripe_event_id, type, payload)` with
   `ON CONFLICT (stripe_event_id) DO NOTHING`. If no row was inserted, the event was
   already processed → return 200 without re-processing.
3. **Apply** the state change in a transaction for handled types (below).
4. **Record result** (`processed_at`, `status`, `error`) on the `stripe_events` row.
5. **Audit** via `subscription.updated` audit-log entry.
6. Return 200 quickly; heavy side-effects (emails) are enqueued.

### Handled event types
| Event | Effect |
|-------|--------|
| `checkout.session.completed` | Link customer/subscription to org; set plan/status |
| `customer.subscription.created` / `.updated` | Sync `status`, `plan`, `current_period_end`, `cancel_at_period_end`, `trial_end` |
| `customer.subscription.deleted` | Set `status = 'canceled'`; revoke gated features at period end |
| `invoice.paid` | Mark period active; clear dunning state |
| `invoice.payment_failed` | Set `status = 'past_due'`; trigger dunning notification |

## Feature gating

Entitlements are derived from `subscriptions.status` + `plan` **server-side**:
- A helper `app.org_entitlement(org uuid)` returns the effective plan/limits.
- RLS/Edge checks gate premium actions (e.g. number of active job posts, team seats,
  advanced search) on entitlements — never on a client flag.
- `past_due`/`canceled` orgs are downgraded to read-only/limited capabilities after any
  configured grace period.

## Security rules (enforced)

- All webhook processing is **server-side** in an Edge Function; never in WeWeb.
- Signatures are always verified; unverified events are rejected.
- Processing is **idempotent** and **deduplicated** by `stripe_event_id`.
- Subscription status is written **only** by the service role from webhooks; there is no
  client-facing write policy on `subscriptions.status`.
- Prices/amounts are never trusted from the client.

## Proof-of-concept test

[`../supabase/tests/040_stripe_events_test.sql`](../supabase/tests/040_stripe_events_test.sql)
asserts that inserting the same `stripe_event_id` twice is a no-op (replayed webhook
protection) and that subscription status transitions are recorded correctly.
