-- 0008 — Messaging: conversations, members, messages, attachments.

create table conversations (
  id          uuid primary key default gen_random_uuid(),
  kind        conversation_kind not null default 'direct',
  subject     text,
  org_id      uuid references organizations(id) on delete set null,
  created_by  uuid references profiles(id),
  last_message_at timestamptz,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create trigger trg_conv_updated_at
  before update on conversations
  for each row execute function app.set_updated_at();
create index idx_conv_last_message on conversations(last_message_at desc);

create table conversation_members (
  id              uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references conversations(id) on delete cascade,
  user_id         uuid not null references profiles(id) on delete cascade,
  last_read_at    timestamptz,
  muted           boolean not null default false,
  created_at      timestamptz not null default now(),
  unique (conversation_id, user_id)
);
create index idx_convmem_user on conversation_members(user_id);
create index idx_convmem_conv on conversation_members(conversation_id);

create table messages (
  id              uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references conversations(id) on delete cascade,
  sender_id       uuid not null references profiles(id) on delete cascade,
  body            text,
  deleted_at      timestamptz,
  created_at      timestamptz not null default now(),
  constraint messages_body_len check (body is null or char_length(body) <= 10000)
);
create index idx_messages_conv on messages(conversation_id, created_at desc);
create index idx_messages_sender on messages(sender_id);

create table message_attachments (
  id             uuid primary key default gen_random_uuid(),
  message_id     uuid not null references messages(id) on delete cascade,
  storage_bucket text not null default 'message-attachments',
  storage_path   text not null,
  file_name      text not null,
  mime_type      text not null,
  size_bytes     bigint not null check (size_bytes > 0 and size_bytes <= 15728640),
  scan_status    document_scan_status not null default 'pending',
  created_at     timestamptz not null default now(),
  unique (storage_bucket, storage_path)
);
create index idx_msgatt_message on message_attachments(message_id);

-- Maintain conversations.last_message_at when a message is posted.
create or replace function app.touch_conversation()
returns trigger
language plpgsql
as $$
begin
  update conversations
    set last_message_at = new.created_at, updated_at = now()
    where id = new.conversation_id;
  return new;
end;
$$;
create trigger trg_messages_touch_conv
  after insert on messages
  for each row execute function app.touch_conversation();
