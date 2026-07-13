/**
 * Edge Function: stripe-webhook
 * EarlyEd Technologies
 *
 * Processes verified Stripe webhook events.
 *
 * Security requirements:
 * - Always verify Stripe-Signature header
 * - Idempotency via stripe_events table
 * - Never trust client-provided subscription status
 * - Log all processing results
 * - Return 200 for known non-retriable errors (prevents Stripe retry loops)
 * - Return 500 for transient errors (allows Stripe to retry)
 */

import Stripe from 'https://esm.sh/stripe@14.21.0?target=deno&no-check'
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'

const stripe = new Stripe(Deno.env.get('STRIPE_SECRET_KEY')!, {
  apiVersion: '2023-10-16',
  httpClient: Stripe.createFetchHttpClient(),
})

const supabase = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
)

serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response('Method not allowed', { status: 405 })
  }

  const signature = req.headers.get('stripe-signature')
  if (!signature) {
    return new Response('Missing stripe-signature header', { status: 400 })
  }

  const rawBody = await req.text()

  let event: Stripe.Event
  try {
    event = stripe.webhooks.constructEvent(
      rawBody,
      signature,
      Deno.env.get('STRIPE_WEBHOOK_SECRET')!
    )
  } catch (err) {
    console.error('Stripe signature verification failed:', err)
    return new Response(
      JSON.stringify({ error: 'Invalid webhook signature' }),
      { status: 400, headers: { 'Content-Type': 'application/json' } }
    )
  }

  // Idempotency check — reject already-processed events
  const { data: existingEvent } = await supabase
    .from('stripe_events')
    .select('id, processing_status')
    .eq('stripe_event_id', event.id)
    .single()

  if (existingEvent?.processing_status === 'processed') {
    return new Response(
      JSON.stringify({ received: true, idempotent: true }),
      { status: 200, headers: { 'Content-Type': 'application/json' } }
    )
  }

  // Record event as processing
  await supabase.from('stripe_events').upsert({
    stripe_event_id: event.id,
    event_type: event.type,
    processing_status: 'processing',
    raw_payload: event,
  }, { onConflict: 'stripe_event_id' })

  try {
    await routeEvent(event)

    await supabase
      .from('stripe_events')
      .update({
        processing_status: 'processed',
        processed_at: new Date().toISOString(),
      })
      .eq('stripe_event_id', event.id)

    return new Response(
      JSON.stringify({ received: true }),
      { status: 200, headers: { 'Content-Type': 'application/json' } }
    )
  } catch (err) {
    const errorMessage = err instanceof Error ? err.message : String(err)
    console.error(`Webhook processing failed for ${event.type}:`, errorMessage)

    await supabase
      .from('stripe_events')
      .update({
        processing_status: 'failed',
        error_message: errorMessage,
      })
      .eq('stripe_event_id', event.id)

    // Return 500 for transient errors so Stripe retries
    return new Response(
      JSON.stringify({ error: 'Processing failed', detail: errorMessage }),
      { status: 500, headers: { 'Content-Type': 'application/json' } }
    )
  }
})

async function routeEvent(event: Stripe.Event): Promise<void> {
  switch (event.type) {
    case 'checkout.session.completed':
      await handleCheckoutCompleted(event.data.object as Stripe.Checkout.Session)
      break

    case 'customer.subscription.created':
    case 'customer.subscription.updated':
      await syncSubscription(event.data.object as Stripe.Subscription)
      break

    case 'customer.subscription.deleted':
      await cancelSubscription(event.data.object as Stripe.Subscription)
      break

    case 'invoice.payment_succeeded':
      await handlePaymentSucceeded(event.data.object as Stripe.Invoice)
      break

    case 'invoice.payment_failed':
      await handlePaymentFailed(event.data.object as Stripe.Invoice)
      break

    case 'customer.subscription.trial_will_end':
      await handleTrialEnding(event.data.object as Stripe.Subscription)
      break

    default:
      console.log(`Unhandled Stripe event type: ${event.type}`)
  }
}

async function handleCheckoutCompleted(session: Stripe.Checkout.Session): Promise<void> {
  if (session.mode !== 'subscription') return

  const organisationId = session.metadata?.organisation_id
  if (!organisationId) {
    throw new Error('Missing organisation_id in checkout session metadata')
  }

  // Link Stripe customer to organisation
  await supabase
    .from('organisations')
    .update({ stripe_customer_id: session.customer as string })
    .eq('id', organisationId)

  await auditLog(null, 'checkout_completed', 'subscription', session.id, {
    organisation_id: organisationId,
    customer_id: session.customer,
    subscription_id: session.subscription,
  })
}

async function syncSubscription(subscription: Stripe.Subscription): Promise<void> {
  const organisationId = subscription.metadata?.organisation_id
  if (!organisationId) {
    // Try to look up by stripe_customer_id
    const { data: org } = await supabase
      .from('organisations')
      .select('id')
      .eq('stripe_customer_id', subscription.customer as string)
      .single()

    if (!org) {
      throw new Error(`Cannot find organisation for Stripe customer: ${subscription.customer}`)
    }
  }

  const resolvedOrgId = organisationId || await getOrgIdByCustomer(subscription.customer as string)
  if (!resolvedOrgId) throw new Error('Cannot resolve organisation_id')

  // Get plan metadata from Stripe product
  let planName = 'unknown'
  let featureFlags = {}

  if (subscription.items.data.length > 0) {
    const priceId = subscription.items.data[0].price.id
    try {
      const price = await stripe.prices.retrieve(priceId, { expand: ['product'] })
      const product = price.product as Stripe.Product
      planName = product.metadata?.plan_name || product.name || 'unknown'
      featureFlags = product.metadata?.feature_flags
        ? JSON.parse(product.metadata.feature_flags)
        : {}
    } catch (err) {
      console.warn('Failed to retrieve Stripe product metadata:', err)
    }
  }

  await supabase.from('subscriptions').upsert({
    organisation_id: resolvedOrgId,
    stripe_customer_id: subscription.customer as string,
    stripe_subscription_id: subscription.id,
    stripe_price_id: subscription.items.data[0]?.price.id,
    plan: planName,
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

  await supabase
    .from('organisations')
    .update({
      feature_flags: featureFlags,
      subscription_plan: planName,
    })
    .eq('id', resolvedOrgId)

  await auditLog(null, 'subscription_synced', 'subscription', subscription.id, {
    organisation_id: resolvedOrgId,
    status: subscription.status,
    plan: planName,
  })
}

async function cancelSubscription(subscription: Stripe.Subscription): Promise<void> {
  const resolvedOrgId = await getOrgIdByCustomer(subscription.customer as string)
  if (!resolvedOrgId) throw new Error('Cannot resolve organisation_id for cancellation')

  await supabase
    .from('subscriptions')
    .update({
      status: 'cancelled',
      cancelled_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
    })
    .eq('stripe_subscription_id', subscription.id)

  await supabase
    .from('organisations')
    .update({
      feature_flags: {},
      subscription_plan: 'free',
    })
    .eq('id', resolvedOrgId)

  // Notify org owner
  await createPaymentNotification(resolvedOrgId, 'subscription_cancelled',
    'Subscription cancelled',
    'Your EarlyEd subscription has been cancelled. You can resubscribe at any time.')

  await auditLog(null, 'subscription_cancelled', 'subscription', subscription.id, {
    organisation_id: resolvedOrgId,
  })
}

async function handlePaymentSucceeded(invoice: Stripe.Invoice): Promise<void> {
  if (!invoice.subscription) return

  await supabase
    .from('subscriptions')
    .update({
      status: 'active',
      current_period_end: new Date((invoice.lines.data[0]?.period?.end || 0) * 1000).toISOString(),
      updated_at: new Date().toISOString(),
    })
    .eq('stripe_subscription_id', invoice.subscription as string)
}

async function handlePaymentFailed(invoice: Stripe.Invoice): Promise<void> {
  if (!invoice.subscription) return

  await supabase
    .from('subscriptions')
    .update({
      status: 'past_due',
      updated_at: new Date().toISOString(),
    })
    .eq('stripe_subscription_id', invoice.subscription as string)

  const resolvedOrgId = await getOrgIdByCustomer(invoice.customer as string)
  if (resolvedOrgId) {
    await createPaymentNotification(
      resolvedOrgId,
      'payment_failed',
      'Payment failed',
      'Your subscription payment failed. Please update your payment method to continue using EarlyEd.'
    )
  }
}

async function handleTrialEnding(subscription: Stripe.Subscription): Promise<void> {
  const resolvedOrgId = subscription.metadata?.organisation_id ||
    await getOrgIdByCustomer(subscription.customer as string)

  if (resolvedOrgId) {
    const daysLeft = subscription.trial_end
      ? Math.ceil((subscription.trial_end * 1000 - Date.now()) / (1000 * 60 * 60 * 24))
      : 0

    await createPaymentNotification(
      resolvedOrgId,
      'trial_ending',
      `Trial ending in ${daysLeft} days`,
      `Your EarlyEd trial ends in ${daysLeft} days. Add a payment method to continue without interruption.`
    )
  }
}

// Helpers

async function getOrgIdByCustomer(customerId: string): Promise<string | null> {
  const { data } = await supabase
    .from('organisations')
    .select('id')
    .eq('stripe_customer_id', customerId)
    .single()
  return data?.id || null
}

async function createPaymentNotification(
  orgId: string,
  type: string,
  title: string,
  body: string
): Promise<void> {
  // Find org owner(s) and create notifications
  const { data: owners } = await supabase
    .from('organisation_members')
    .select('user_id')
    .eq('organisation_id', orgId)
    .eq('role', 'owner')
    .eq('status', 'active')

  if (!owners) return

  const notifications = owners.map((owner: { user_id: string }) => ({
    recipient_id: owner.user_id,
    type,
    title,
    body,
    reference_type: 'subscription',
    metadata: { organisation_id: orgId },
  }))

  await supabase.from('notifications').insert(notifications)
}

async function auditLog(
  actorId: string | null,
  action: string,
  resourceType: string,
  resourceId: string,
  metadata: Record<string, unknown>
): Promise<void> {
  await supabase.from('audit_logs').insert({
    actor_id: actorId,
    action,
    resource_type: resourceType,
    resource_id: resourceId,
    metadata,
  })
}
