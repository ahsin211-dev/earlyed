-- Stripe webhook idempotency + subscription sync tests. See docs/08.
begin;

select tests.create_user('e2222222-2222-2222-2222-222222222222', 'stripe-owner@test.dev');
insert into organizations(id, legal_name, created_by)
values ('f2222222-2222-2222-2222-222222222222','Billing Org','e2222222-2222-2222-2222-222222222222');
insert into subscriptions(org_id, stripe_subscription_id, plan, status)
values ('f2222222-2222-2222-2222-222222222222','sub_123','trial','trialing');

-- First delivery of an event is inserted.
insert into stripe_events(stripe_event_id, type, status) values ('evt_1','invoice.paid','received');
select tests.assert((select count(*) from stripe_events where stripe_event_id = 'evt_1') = 1,
  'stripe event recorded');

-- Replayed event (same id) is a no-op: ON CONFLICT DO NOTHING inserts zero rows.
with ins as (
  insert into stripe_events(stripe_event_id, type, status) values ('evt_1','invoice.paid','received')
  on conflict (stripe_event_id) do nothing
  returning 1
)
select tests.assert((select count(*) from ins) = 0, 'replayed webhook event is ignored (idempotent)');

-- Subscription status is synchronized (as the webhook handler would do).
update subscriptions set status = 'active', plan = 'starter'
  where stripe_subscription_id = 'sub_123';
select tests.assert(
  (select status from subscriptions where stripe_subscription_id = 'sub_123') = 'active',
  'subscription status transitions to active');

-- Entitlement helper reflects active status.
select tests.assert(
  (select active from app.org_entitlement('f2222222-2222-2222-2222-222222222222')),
  'org_entitlement reports active for active subscription');

-- past_due after grace expiry is inactive.
update subscriptions set status = 'past_due', current_period_end = now() - interval '1 day'
  where stripe_subscription_id = 'sub_123';
select tests.assert(
  (select active from app.org_entitlement('f2222222-2222-2222-2222-222222222222')) = false,
  'org_entitlement reports inactive for expired past_due subscription');

rollback;
