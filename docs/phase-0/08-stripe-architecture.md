# Stripe Architecture

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Business Model (Assumed)

- **Billing entity:** Organizations (childcare centres, staffing agencies)
- **Professionals:** Free access (marketplace supply side)
- **Plans:** Monthly and annual tiers with feature gating
- **Trials:** Configurable per plan (e.g., 14 days)

Confirm with stakeholders before Phase 3 implementation.

---

## Components

```mermaid
flowchart LR
    subgraph weweb [WeWeb]
        UI[Org Billing UI]
    end

    subgraph edge [Edge Functions]
        CS[create-checkout-session]
        CP[create-portal-session]
        WH[stripe-webhook]
    end

    subgraph stripe [Stripe - EarlyEd Account]
        Products[Products & Prices]
        Checkout[Checkout]
        Portal[Customer Portal]
        WHAPI[Webhooks]
    end

    subgraph db [PostgreSQL]
        SUB[subscriptions]
        SE[stripe_events]
        ORG[organizations]
    end

    UI -->|JWT| CS
    CS --> Checkout
    UI -->|redirect| Checkout
    Checkout -->|success| UI
    UI --> CP
    CP --> Portal
    WHAPI --> WH
    WH --> SUB
    WH --> SE
    CS --> ORG
```

---

## Stripe Objects Mapping

| Stripe Object | PostgreSQL Table | Notes |
|---------------|------------------|-------|
| Customer | `subscriptions.stripe_customer_id` + `organizations` | One customer per org |
| Subscription | `subscriptions` | Status synced from webhooks |
| Product/Price | `platform_config` or seed table | Plan codes: `starter`, `professional`, `enterprise` |
| Invoice | Stripe API via portal | Not duplicated; cache summary optional |
| Event | `stripe_events` | Full payload + processing status |

---

## Checkout Flow

1. Org Owner clicks "Upgrade" in WeWeb
2. WeWeb calls Edge Function `create-checkout-session` with:
   - `organization_id`
   - `price_id` (from server-side plan config — **not client-calculated amount**)
3. Edge Function:
   - Verifies caller is org owner (or finance admin)
   - Creates/retrieves Stripe Customer
   - Creates Checkout Session with `metadata.organization_id`
   - Returns session URL
4. WeWeb redirects to Stripe Checkout
5. On success/cancel, redirect to WeWeb billing page
6. **Subscription state updated only via webhook** — not on redirect

---

## Customer Portal Flow

1. Owner clicks "Manage Billing"
2. Edge Function `create-portal-session` creates portal session
3. Redirect to Stripe-hosted portal for:
   - Payment method update
   - Invoice history
   - Plan change
   - Cancellation

---

## Webhook Processing

**Endpoint:** `POST /functions/v1/stripe-webhook`  
**Verification:** `stripe.webhooks.constructEvent()` with `STRIPE_WEBHOOK_SECRET`

### Idempotency

```sql
INSERT INTO stripe_events (stripe_event_id, event_type, payload, status)
VALUES ($1, $2, $3, 'processing')
ON CONFLICT (stripe_event_id) DO NOTHING
RETURNING id;

-- If no row returned → already processed → return 200
```

### Handled Events (v1)

| Event | Action |
|-------|--------|
| `checkout.session.completed` | Link customer, initial subscription |
| `customer.subscription.created` | Insert/update `subscriptions` |
| `customer.subscription.updated` | Sync status, plan, period dates |
| `customer.subscription.deleted` | Set status `canceled` |
| `invoice.paid` | Clear past_due flags |
| `invoice.payment_failed` | Set `past_due`, notify org owner |
| `customer.subscription.trial_will_end` | Notification 3 days before |

### Subscription Sync Fields

| Field | Source |
|-------|--------|
| `status` | Stripe subscription status |
| `plan_code` | Price lookup key |
| `current_period_start/end` | Stripe periods |
| `trial_end` | Stripe trial_end |
| `cancel_at_period_end` | Stripe flag |

**Never trust** subscription status from WeWeb client.

---

## Feature Gating

PostgreSQL function:

```sql
auth_ext.org_has_feature(org_id, feature_code) → boolean
```

Reads `subscriptions.status` + `plan_code` → feature matrix in `plan_features` table.

WeWeb may hide UI elements for UX, but **RLS and RPCs enforce** features:

Example: `publish_job` RPC checks `org_has_feature(org_id, 'unlimited_job_posts')`.

---

## Failed Payment Handling

1. Webhook `invoice.payment_failed`
2. Update `subscriptions.status = 'past_due'`
3. Insert notification for org owner + finance admin
4. Grace period (configurable, e.g., 7 days) before feature restriction
5. After grace: restrict publish new shifts (not cancel existing bookings)

---

## Security Requirements

| Requirement | Implementation |
|-------------|----------------|
| Webhook signature verification | Stripe SDK in Edge Function |
| Idempotent processing | `stripe_events.stripe_event_id` UNIQUE |
| No secret key in frontend | Edge Functions only |
| Price integrity | Server-side price_id lookup |
| Audit | Log subscription changes to `audit_logs` |
| Replay protection | Event ID dedup + timestamp tolerance |

---

## Environment Configuration

| Variable | Location | Dev | Prod |
|----------|----------|-----|------|
| `STRIPE_SECRET_KEY` | Edge secret | `sk_test_...` | `sk_live_...` |
| `STRIPE_WEBHOOK_SECRET` | Edge secret | CLI tunnel secret | Dashboard endpoint secret |
| `STRIPE_PUBLISHABLE_KEY` | WeWeb (public) | `pk_test_...` | `pk_live_...` |

Separate webhook endpoints per environment.

---

## Testing

| Test | Method |
|------|--------|
| Webhook signature invalid | Unit test → 400 |
| Duplicate event | Insert twice → single subscription update |
| Checkout completed | Stripe CLI fixture |
| Plan upgrade | subscription.updated event |
| Payment failed | invoice.payment_failed → past_due |

Proof of concept: `supabase/functions/stripe-webhook/index.ts`

---

## Reporting

Finance admin dashboard reads:
- `subscriptions` table (synced state)
- Optional nightly Stripe API reconciliation job (Edge Function cron)

MRR calculated from active subscriptions in PostgreSQL materialized view.

---

## Open Questions

1. Exact plan tiers and feature matrix?
2. Annual discount percentage?
3. Tax handling (Stripe Tax for AU GST)?
4. Refund policy — manual via Stripe dashboard only?
