# Stripe Subscription Architecture — EarlyEd Technologies

## Principles

1. **Stripe is the source of truth** for subscription status. The database reflects Stripe's state; it never leads it.
2. **Webhook events are verified** using Stripe's webhook signature before any processing.
3. **Idempotency** is enforced by storing processed `stripe_event_id` values and rejecting duplicates.
4. **No frontend price calculation** — subscription amounts, plan features, and trial periods come from Stripe's product catalogue.
5. **No service key in the browser** — all Stripe API calls from the server use the Stripe secret key stored in Supabase Secrets.

---

## Subscription Plans

Organisation subscription plans are defined in the Stripe Dashboard (not hardcoded in code):

| Plan | Billing | Features |
|---|---|---|
| Starter | Monthly / Annual | Up to 5 job postings, basic search |
| Professional | Monthly / Annual | Unlimited postings, priority search, analytics |
| Enterprise | Annual (custom) | Multi-location, dedicated support, custom integrations |

Plan metadata in Stripe products includes a `feature_flags` JSON field that the webhook processor writes to the `organisations.feature_flags` column in PostgreSQL.

---

## Subscription Flow

### 1. Initiate Subscription (Stripe Checkout)

```
Org Owner clicks "Subscribe" in WeWeb →
WeWeb calls Edge Fn (create-checkout-session) →
Edge Fn verifies JWT + org ownership →
Edge Fn calls Stripe API: checkout.sessions.create({
  customer: stripe_customer_id,  // created on org creation
  line_items: [{ price: plan_price_id, quantity: 1 }],
  mode: 'subscription',
  success_url: '{app_url}/billing/success?session_id={CHECKOUT_SESSION_ID}',
  cancel_url: '{app_url}/billing',
  metadata: { organisation_id: org_id }
}) →
Return { checkoutUrl } to WeWeb →
WeWeb redirects to Stripe-hosted Checkout
```

### 2. Webhook Processing

```
Stripe → POST /functions/v1/stripe-webhook →
Edge Fn verifies Stripe-Signature header →
Check stripe_events for duplicate (idempotency) →
Route to event handler →
Update subscriptions table →
Update organisation feature_flags →
Write audit_log →
Return 200
```

### 3. Billing Portal

```
Org Owner clicks "Manage Billing" →
WeWeb calls Edge Fn (create-portal-session) →
Edge Fn verifies JWT + org ownership →
Edge Fn calls Stripe API: billingPortal.sessions.create({
  customer: stripe_customer_id,
  return_url: '{app_url}/billing'
}) →
Return { portalUrl } to WeWeb →
WeWeb redirects to Stripe-hosted Portal
```

---

## Webhook Events Handled

| Event | Action |
|---|---|
| `checkout.session.completed` | Confirm trial/subscription start; store subscription ID |
| `customer.subscription.created` | Create/update `subscriptions` row; set status |
| `customer.subscription.updated` | Update plan, status, period end, cancel_at |
| `customer.subscription.deleted` | Set status to `cancelled`; revoke feature access |
| `invoice.payment_succeeded` | Update `current_period_end`; clear past_due flag |
| `invoice.payment_failed` | Set status to `past_due`; trigger payment-failure notification |
| `invoice.upcoming` | Trigger renewal reminder notification |
| `customer.subscription.trial_will_end` | Trigger trial expiry notification |
| `charge.dispute.created` | Alert finance admin; flag account |

---

## Edge Function: `stripe-webhook`

```typescript
// supabase/functions/stripe-webhook/index.ts
import Stripe from 'https://esm.sh/stripe@12.18.0?target=deno&no-check'
import { createClient } from '@supabase/supabase-js'
import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'

const stripe = new Stripe(Deno.env.get('STRIPE_SECRET_KEY')!, {
  apiVersion: '2023-10-16',
  httpClient: Stripe.createFetchHttpClient(),
})

const supabase = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
)

serve(async (req) => {
  const signature = req.headers.get('stripe-signature')
  const body = await req.text()

  let event: Stripe.Event
  try {
    event = stripe.webhooks.constructEvent(
      body,
      signature!,
      Deno.env.get('STRIPE_WEBHOOK_SECRET')!
    )
  } catch (err) {
    console.error('Webhook signature verification failed:', err)
    return new Response(JSON.stringify({ error: 'Invalid signature' }), { status: 400 })
  }

  // Idempotency check
  const { data: existingEvent } = await supabase
    .from('stripe_events')
    .select('id, processing_status')
    .eq('stripe_event_id', event.id)
    .single()

  if (existingEvent?.processing_status === 'processed') {
    return new Response(JSON.stringify({ received: true, idempotent: true }), { status: 200 })
  }

  // Record event as processing
  await supabase.from('stripe_events').upsert({
    stripe_event_id: event.id,
    event_type: event.type,
    processing_status: 'processing',
    raw_payload: event,
  })

  try {
    await handleStripeEvent(event)

    await supabase.from('stripe_events')
      .update({ processing_status: 'processed', processed_at: new Date().toISOString() })
      .eq('stripe_event_id', event.id)

    return new Response(JSON.stringify({ received: true }), { status: 200 })
  } catch (err) {
    console.error('Webhook processing error:', err)
    await supabase.from('stripe_events')
      .update({ processing_status: 'failed', error_message: String(err) })
      .eq('stripe_event_id', event.id)

    // Return 200 to prevent Stripe from retrying non-retriable errors
    // Return 500 for transient errors so Stripe retries
    return new Response(JSON.stringify({ error: 'Processing failed' }), { status: 500 })
  }
})

async function handleStripeEvent(event: Stripe.Event) {
  switch (event.type) {
    case 'customer.subscription.created':
    case 'customer.subscription.updated':
      await syncSubscription(event.data.object as Stripe.Subscription)
      break
    case 'customer.subscription.deleted':
      await cancelSubscription(event.data.object as Stripe.Subscription)
      break
    case 'invoice.payment_failed':
      await handlePaymentFailed(event.data.object as Stripe.Invoice)
      break
    case 'invoice.payment_succeeded':
      await handlePaymentSucceeded(event.data.object as Stripe.Invoice)
      break
    default:
      console.log(`Unhandled event type: ${event.type}`)
  }
}

async function syncSubscription(subscription: Stripe.Subscription) {
  const organisationId = subscription.metadata.organisation_id
  if (!organisationId) throw new Error('Missing organisation_id in subscription metadata')

  // Retrieve plan feature flags from Stripe product metadata
  const priceId = subscription.items.data[0].price.id
  const price = await stripe.prices.retrieve(priceId, { expand: ['product'] })
  const product = price.product as Stripe.Product
  const featureFlags = product.metadata.feature_flags
    ? JSON.parse(product.metadata.feature_flags)
    : {}

  await supabase.from('subscriptions').upsert({
    organisation_id: organisationId,
    stripe_customer_id: subscription.customer as string,
    stripe_subscription_id: subscription.id,
    stripe_price_id: priceId,
    plan: product.metadata.plan_name || 'unknown',
    status: subscription.status,
    trial_ends_at: subscription.trial_end
      ? new Date(subscription.trial_end * 1000).toISOString()
      : null,
    current_period_end: new Date(subscription.current_period_end * 1000).toISOString(),
    cancel_at: subscription.cancel_at
      ? new Date(subscription.cancel_at * 1000).toISOString()
      : null,
    updated_at: new Date().toISOString(),
  }, { onConflict: 'organisation_id' })

  // Update organisation feature flags
  await supabase.from('organisations')
    .update({ feature_flags: featureFlags, subscription_plan: product.metadata.plan_name })
    .eq('id', organisationId)

  // Audit log
  await supabase.from('audit_logs').insert({
    actor_id: null, // System action
    action: 'subscription_updated',
    resource_type: 'subscription',
    resource_id: subscription.id,
    metadata: {
      organisation_id: organisationId,
      status: subscription.status,
      plan: product.metadata.plan_name,
    }
  })
}

async function cancelSubscription(subscription: Stripe.Subscription) {
  const organisationId = subscription.metadata.organisation_id
  await supabase.from('subscriptions')
    .update({ status: 'cancelled', updated_at: new Date().toISOString() })
    .eq('stripe_subscription_id', subscription.id)

  await supabase.from('organisations')
    .update({ feature_flags: {}, subscription_plan: 'free' })
    .eq('id', organisationId)
}

async function handlePaymentFailed(invoice: Stripe.Invoice) {
  const subscriptionId = invoice.subscription as string
  await supabase.from('subscriptions')
    .update({ status: 'past_due', updated_at: new Date().toISOString() })
    .eq('stripe_subscription_id', subscriptionId)

  // Trigger notification to org owner
  const { data: sub } = await supabase
    .from('subscriptions')
    .select('organisation_id')
    .eq('stripe_subscription_id', subscriptionId)
    .single()

  if (sub) {
    await supabase.from('notifications').insert({
      recipient_id: null, // Will be looked up by Edge Fn notification system
      type: 'payment_failed',
      title: 'Payment failed',
      body: 'Your subscription payment failed. Please update your payment method.',
      reference_type: 'subscription',
      metadata: { organisation_id: sub.organisation_id }
    })
  }
}

async function handlePaymentSucceeded(invoice: Stripe.Invoice) {
  const subscriptionId = invoice.subscription as string
  await supabase.from('subscriptions')
    .update({ status: 'active', updated_at: new Date().toISOString() })
    .eq('stripe_subscription_id', subscriptionId)
}
```

---

## Feature Gating

Subscription features are enforced server-side:

1. `organisations.feature_flags` column (JSONB) is set by the webhook processor.
2. Edge Functions check `feature_flags` before allowing privileged actions (e.g. posting more than the plan limit of jobs).
3. WeWeb reads `feature_flags` from the organisations table (via RLS-protected query) to show/hide UI elements — but WeWeb conditions are UI-only. The Edge Function is the enforcement point.

```sql
-- Example feature flag check in an Edge Function or stored procedure
SELECT feature_flags->>'max_active_jobs' AS max_active_jobs
FROM organisations
WHERE id = p_organisation_id;
-- If max_active_jobs is null or cast to int is exceeded, reject the action
```

---

## Test Webhook Events

Use Stripe CLI to test locally:

```bash
stripe listen --forward-to http://localhost:54321/functions/v1/stripe-webhook
stripe trigger customer.subscription.created
stripe trigger invoice.payment_failed
stripe trigger customer.subscription.deleted
```
