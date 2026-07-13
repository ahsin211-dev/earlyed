# 8. Stripe Architecture

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Overview

Organization-level subscription billing via Stripe. Subscription state in PostgreSQL is **authoritative only when synced from verified Stripe webhook events** — never from WeWeb or client payloads.

## Subscription Model

| Plan | Billing | Target | Features (indicative) |
|------|---------|--------|----------------------|
| Starter | Monthly / Annual | Small centres | 1 location, 5 active job posts, basic search |
| Professional | Monthly / Annual | Multi-room centres | 3 locations, unlimited posts, messaging |
| Enterprise | Monthly / Annual | Groups / staffing agencies | Unlimited locations, API, priority support |

**Business confirmation required** for final tiers and feature gates.

## Architecture

```mermaid
flowchart TB
    subgraph weweb [WeWeb]
        UI[Billing Settings Page]
    end

    subgraph edge [Edge Functions]
        CCS[create-checkout-session]
        CPS[create-portal-session]
        SWH[stripe-webhook]
    end

    subgraph stripe [Stripe]
        CO[Checkout]
        CP[Customer Portal]
        WH[Webhooks]
    end

    subgraph db [PostgreSQL]
        SUB[subscriptions]
        SE[stripe_events]
        PC[subscription_plans]
    end

    UI -->|Request checkout| CCS
    CCS -->|Create session| CO
    CO -->|Redirect| UI
    UI -->|Manage billing| CPS
    CPS -->|Portal URL| CP
    WH -->|POST signed event| SWH
    SWH -->|Idempotent upsert| SUB
    SWH -->|Log event| SE
    SUB -->|Feature gating| UI
```

## Database Tables

### `subscription_plans`

```sql
subscription_plans (
  id uuid PK,
  stripe_product_id text NOT NULL,
  stripe_price_id_monthly text,
  stripe_price_id_annual text,
  name text NOT NULL,
  features jsonb NOT NULL,  -- {"max_locations": 3, "messaging": true}
  is_active boolean DEFAULT true
)
```

### `subscriptions`

```sql
subscriptions (
  id uuid PK,
  organization_id uuid FK UNIQUE,
  stripe_customer_id text NOT NULL,
  stripe_subscription_id text UNIQUE,
  plan_id uuid FK,
  status subscription_status NOT NULL,
  trial_ends_at timestamptz,
  current_period_start timestamptz,
  current_period_end timestamptz,
  cancel_at_period_end boolean DEFAULT false,
  cancelled_at timestamptz,
  synced_at timestamptz NOT NULL  -- last webhook sync
)
```

### `stripe_events` (idempotency)

```sql
stripe_events (
  id uuid PK,
  stripe_event_id text UNIQUE NOT NULL,
  event_type text NOT NULL,
  payload jsonb NOT NULL,
  processed_at timestamptz,
  processing_result text,  -- success, error, skipped
  error_message text
)
```

## Edge Functions

### `create-checkout-session`

**Input:** `{ organization_id, price_id, success_url, cancel_url }`

1. Validate JWT; caller must be `org_owner` or `finance_admin`
2. Get or create Stripe Customer for organization
3. Create Checkout Session with server-side `price_id` (never client-provided amount)
4. Return `{ checkout_url }`

### `create-portal-session`

**Input:** `{ organization_id, return_url }`

1. Validate JWT; org owner or finance admin
2. Create Billing Portal session
3. Return `{ portal_url }`

### `stripe-webhook`

**Input:** Raw Stripe event + `stripe-signature` header

1. Verify webhook signature with `STRIPE_WEBHOOK_SECRET`
2. Check `stripe_events` for duplicate `event.id` → return 200 if already processed
3. Insert event record (transaction)
4. Process by type (see below)
5. Mark `processed_at` and result
6. Return 200 (Stripe retries on non-2xx)

## Webhook Event Handling

| Event | Action |
|-------|--------|
| `checkout.session.completed` | Link customer to org; create/update subscription |
| `customer.subscription.created` | Insert/update `subscriptions` row |
| `customer.subscription.updated` | Sync status, period, plan |
| `customer.subscription.deleted` | Set status `cancelled` |
| `invoice.paid` | Log; clear `past_due` if applicable |
| `invoice.payment_failed` | Set status `past_due`; notify org owner |
| `customer.subscription.trial_will_end` | Notify 3 days before trial end |

### Idempotency

```sql
-- In stripe-webhook handler
INSERT INTO stripe_events (stripe_event_id, event_type, payload)
VALUES ($1, $2, $3)
ON CONFLICT (stripe_event_id) DO NOTHING
RETURNING id;

-- If no row returned → already processed → return 200
```

## Feature Gating

```sql
CREATE OR REPLACE FUNCTION org_has_feature(
  p_org_id uuid,
  p_feature text
) RETURNS boolean AS $$
  SELECT EXISTS (
    SELECT 1
    FROM subscriptions s
    JOIN subscription_plans p ON p.id = s.plan_id
    WHERE s.organization_id = p_org_id
    AND s.status IN ('active', 'trialing')
    AND (p.features ->> p_feature)::boolean IS TRUE
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER;
```

Used in:
- RLS policies (e.g. block job publish if over limit)
- Edge Functions (messaging enablement)
- WeWeb displays upgrade prompts (UX only; not security)

### Example Limits

| Feature key | Starter | Professional | Enterprise |
|-------------|---------|--------------|------------|
| `max_locations` | 1 | 3 | -1 (unlimited) |
| `max_active_jobs` | 5 | -1 | -1 |
| `messaging` | false | true | true |
| `advanced_search` | false | true | true |
| `api_access` | false | false | true |

## Security Requirements

| Requirement | Implementation |
|-------------|----------------|
| Webhook signature verification | `stripe.webhooks.constructEvent()` |
| Idempotent processing | `stripe_events.stripe_event_id` UNIQUE |
| No client trust | Price IDs from `subscription_plans` table only |
| Service key isolation | Stripe secret in Edge Function env only |
| Audit trail | `audit_logs` on subscription changes |
| Failed payment handling | Status sync + notification + grace period |

## WeWeb Integration

WeWeb **must not**:
- Process webhooks
- Store Stripe secret keys
- Set subscription status directly
- Pass custom prices to Stripe

WeWeb **should**:
- Call `create-checkout-session` Edge Function on upgrade click
- Call `create-portal-session` for "Manage Billing"
- Read `subscriptions.status` and `subscription_plans.features` for UI
- Show upgrade prompts when feature gate returns false

## Environment Configuration

| Env | Stripe Mode | Webhook Endpoint |
|-----|-------------|------------------|
| Development | Test | `http://localhost:54321/functions/v1/stripe-webhook` |
| Staging | Test | `https://{staging-ref}.supabase.co/functions/v1/stripe-webhook` |
| Production | Live | `https://{prod-ref}.supabase.co/functions/v1/stripe-webhook` |

Use separate webhook secrets per environment.

## Testing

- Unit tests: `tests/stripe/webhook_tests.ts`
- Stripe CLI: `stripe listen --forward-to localhost:54321/functions/v1/stripe-webhook`
- Test cards: `4242...` success, `4000...0002` decline
- Replay test: send same event ID twice → second returns 200, no duplicate subscription update

## Cost Estimate (Stripe)

| Item | Cost |
|------|------|
| Stripe platform | 2.9% + 30¢ per successful charge (AU) |
| Billing (Stripe Billing) | 0.5% of recurring volume |
| No per-seat Stripe cost | Organizations billed, not professionals |

## Open Questions

1. Trial length (14 or 30 days)?
2. Grace period after `past_due` before feature lockout?
3. Annual discount percentage?
4. Enterprise custom pricing via Stripe Quotes?
