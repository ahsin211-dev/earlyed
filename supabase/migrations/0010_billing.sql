-- 0010 — Stripe billing: subscriptions + idempotent webhook event ledger.

create table subscriptions (
  id                     uuid primary key default gen_random_uuid(),
  org_id                 uuid not null references organizations(id) on delete cascade,
  stripe_customer_id     text,
  stripe_subscription_id text,
  plan                   subscription_plan not null default 'trial',
  status                 subscription_status not null default 'trialing',
  current_period_end     timestamptz,
  trial_end              timestamptz,
  cancel_at_period_end   boolean not null default false,
  seats                  integer not null default 1 check (seats >= 1),
  version                integer not null default 1,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  unique (org_id),
  unique (stripe_subscription_id)
);
create trigger trg_sub_version
  before update on subscriptions
  for each row execute function app.bump_version();
create index idx_sub_customer on subscriptions(stripe_customer_id);
create index idx_sub_status on subscriptions(status);

-- Idempotency ledger for Stripe webhooks. INSERT ON CONFLICT DO NOTHING dedupes replays.
create table stripe_events (
  stripe_event_id text primary key,          -- Stripe's event.id
  type            text not null,
  payload         jsonb,
  status          text not null default 'received', -- received | processed | error
  error           text,
  received_at     timestamptz not null default now(),
  processed_at    timestamptz
);
create index idx_stripe_events_type on stripe_events(type);
create index idx_stripe_events_status on stripe_events(status);

-- Effective entitlement for an organization, derived server-side (never from client).
create or replace function app.org_entitlement(org uuid)
returns table (plan subscription_plan, status subscription_status, active boolean)
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  select s.plan,
         s.status,
         (s.status in ('trialing','active')
           or (s.status = 'past_due' and s.current_period_end > now())) as active
  from public.subscriptions s
  where s.org_id = org;
$$;
