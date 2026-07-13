# Stripe Subscription Architecture

## Objectives

- Support monthly/annual organization subscriptions with trials.
- Keep PostgreSQL subscription state synchronized from verified Stripe events.
- Enforce idempotent, replay-safe webhook processing.
- Gate premium features server-side.

## Stripe entities

- Products/Prices: plan catalog (monthly/annual tiers).
- Customer: 1 per organization.
- Subscription: billing lifecycle state.
- Checkout Session: subscription initiation/upgrade entrypoint.
- Billing Portal Session: customer self-service.

## Database model linkage

`subscriptions` (authoritative internal state):

- `organization_id`
- `stripe_customer_id`
- `stripe_subscription_id`
- `stripe_price_id`
- `status` (`trialing`, `active`, `past_due`, `canceled`, `unpaid`, etc.)
- `current_period_start`, `current_period_end`
- `cancel_at_period_end`
- `last_synced_at`

`stripe_events` (idempotency ledger):

- `stripe_event_id` (unique)
- `event_type`
- `payload_json`
- `processed_at`
- `processing_status`
- `error_message`

## Webhook processing flow

1. Stripe posts event to Edge Function endpoint.
2. Function verifies signature with webhook secret.
3. Event ID inserted into `stripe_events`; duplicates rejected.
4. Event mapped to subscription state transition logic.
5. `subscriptions` updated in transaction.
6. Feature gates refreshed (DB-driven checks).
7. Processing result logged for observability.

## Required event coverage (minimum)

- `checkout.session.completed`
- `customer.subscription.created`
- `customer.subscription.updated`
- `customer.subscription.deleted`
- `invoice.paid`
- `invoice.payment_failed`

## Security controls

- Never trust frontend for billing status.
- Verify Stripe signature on every webhook call.
- Rate-limit endpoint and reject malformed payloads.
- Keep Stripe keys and webhook secret in server-side environment only.
- Record all processing failures with retry strategy.

## Idempotency strategy

- Unique constraint on `stripe_event_id`.
- Upsert with deterministic transition handlers.
- Safe retries for transient failures; do not double-apply side effects.

## Feature gating

- Gate org premium capabilities by DB-computed entitlement view.
- WeWeb reads entitlement flags; cannot override them.
- Grace period policies encoded in DB logic (not frontend).

## Phase 0 proof-of-concept criteria

1. Valid webhook updates subscription state in PostgreSQL.
2. Replayed webhook is ignored as duplicate but logged.
3. Invalid signature is rejected with no state change.
4. Entitlement view reflects changed subscription status.
