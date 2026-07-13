-- 0009 — Notifications, preferences, delivery log.

create table notifications (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references profiles(id) on delete cascade,
  event        notification_event not null,
  title        text not null,
  body         text,
  data         jsonb not null default '{}'::jsonb,
  resource_type text,
  resource_id  uuid,
  read_at      timestamptz,
  created_at   timestamptz not null default now()
);
create index idx_notif_user on notifications(user_id, created_at desc);
create index idx_notif_unread on notifications(user_id) where read_at is null;

-- Per-user channel preferences keyed by event. Default all in-app on.
create table notification_preferences (
  user_id      uuid primary key references profiles(id) on delete cascade,
  in_app       jsonb not null default '{}'::jsonb, -- { "booking_accepted": true, ... }
  email        jsonb not null default '{}'::jsonb,
  sms          jsonb not null default '{}'::jsonb,
  updated_at   timestamptz not null default now()
);
create trigger trg_notifpref_updated_at
  before update on notification_preferences
  for each row execute function app.set_updated_at();

-- Delivery attempts for email/sms (idempotent, retry-aware).
create table notification_deliveries (
  id              uuid primary key default gen_random_uuid(),
  notification_id uuid not null references notifications(id) on delete cascade,
  channel         notification_channel not null,
  status          delivery_status not null default 'queued',
  provider        text,
  provider_msg_id text,
  attempts        integer not null default 0,
  last_error      text,
  idempotency_key text unique,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);
create trigger trg_notifdel_updated_at
  before update on notification_deliveries
  for each row execute function app.set_updated_at();
create index idx_notifdel_notification on notification_deliveries(notification_id);
create index idx_notifdel_status on notification_deliveries(status);
