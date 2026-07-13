-- Migration 007: Messaging and Notifications
-- EarlyEd Technologies

-- ============================================================
-- conversations
-- ============================================================

CREATE TABLE public.conversations (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  type            conversation_type NOT NULL DEFAULT 'direct',
  subject         TEXT,
  created_by      UUID NOT NULL REFERENCES public.profiles(id),
  status          TEXT NOT NULL DEFAULT 'active'
                    CHECK (status IN ('active', 'archived', 'moderated')),
  reference_type  TEXT,   -- e.g. 'booking', 'application', 'job'
  reference_id    UUID,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER set_conversations_updated_at
  BEFORE UPDATE ON public.conversations
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_conversations_created_by ON public.conversations (created_by);
CREATE INDEX idx_conversations_type ON public.conversations (type);

-- ============================================================
-- conversation_members
-- ============================================================

CREATE TABLE public.conversation_members (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  user_id         UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role            TEXT NOT NULL DEFAULT 'participant'
                    CHECK (role IN ('participant', 'admin', 'support')),
  joined_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_read_at    TIMESTAMPTZ,
  is_muted        BOOLEAN NOT NULL DEFAULT FALSE,
  left_at         TIMESTAMPTZ,

  CONSTRAINT conversation_members_unique UNIQUE (conversation_id, user_id)
);

CREATE INDEX idx_conv_members_user ON public.conversation_members (user_id)
  WHERE left_at IS NULL;
CREATE INDEX idx_conv_members_conversation ON public.conversation_members (conversation_id);

-- Function: get unread count for a user
CREATE OR REPLACE FUNCTION public.unread_message_count(p_user_id UUID)
RETURNS INTEGER
LANGUAGE sql
SECURITY DEFINER
STABLE
AS $$
  SELECT COUNT(DISTINCT m.conversation_id)::INTEGER
  FROM public.messages m
  JOIN public.conversation_members cm ON cm.conversation_id = m.conversation_id
  WHERE cm.user_id = p_user_id
    AND cm.left_at IS NULL
    AND m.sent_at > COALESCE(cm.last_read_at, '1970-01-01')
    AND m.sender_id <> p_user_id
    AND m.is_deleted = FALSE;
$$;

-- ============================================================
-- messages
-- ============================================================

CREATE TABLE public.messages (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  sender_id       UUID NOT NULL REFERENCES public.profiles(id),
  body            TEXT,         -- null if deleted
  is_deleted      BOOLEAN NOT NULL DEFAULT FALSE,
  sent_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  edited_at       TIMESTAMPTZ,
  metadata        JSONB NOT NULL DEFAULT '{}',

  CONSTRAINT messages_body_or_deleted
    CHECK (is_deleted = TRUE OR (body IS NOT NULL AND body <> ''))
);

CREATE INDEX idx_messages_conversation ON public.messages (conversation_id, sent_at DESC);
CREATE INDEX idx_messages_sender ON public.messages (sender_id);
CREATE INDEX idx_messages_unread ON public.messages (conversation_id, sent_at)
  WHERE is_deleted = FALSE;

-- ============================================================
-- message_attachments
-- ============================================================

CREATE TABLE public.message_attachments (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  message_id      UUID NOT NULL REFERENCES public.messages(id) ON DELETE CASCADE,
  storage_path    TEXT NOT NULL,
  storage_bucket  TEXT NOT NULL DEFAULT 'message-attachments',
  file_name       TEXT NOT NULL,
  file_size       INTEGER,
  mime_type       TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT message_attachments_file_size_limit
    CHECK (file_size IS NULL OR file_size <= 26214400)  -- 25MB
);

CREATE INDEX idx_message_attachments_message ON public.message_attachments (message_id);

-- ============================================================
-- notifications
-- ============================================================

CREATE TABLE public.notifications (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_id    UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  type            TEXT NOT NULL,
  title           TEXT NOT NULL,
  body            TEXT NOT NULL,
  reference_type  TEXT,
  reference_id    UUID,
  metadata        JSONB NOT NULL DEFAULT '{}',
  read_at         TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_notifications_recipient ON public.notifications (recipient_id, created_at DESC);
CREATE INDEX idx_notifications_unread ON public.notifications (recipient_id)
  WHERE read_at IS NULL;

-- ============================================================
-- notification_preferences
-- ============================================================

CREATE TABLE public.notification_preferences (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  event_type      TEXT NOT NULL,
  in_app_enabled  BOOLEAN NOT NULL DEFAULT TRUE,
  email_enabled   BOOLEAN NOT NULL DEFAULT TRUE,
  sms_enabled     BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT notification_preferences_unique UNIQUE (user_id, event_type)
);

CREATE INDEX idx_notification_prefs_user ON public.notification_preferences (user_id);

-- ============================================================
-- notification_delivery_log
-- ============================================================

CREATE TABLE public.notification_delivery_log (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  notification_id UUID NOT NULL REFERENCES public.notifications(id) ON DELETE CASCADE,
  channel         notification_channel NOT NULL,
  status          delivery_status NOT NULL DEFAULT 'pending',
  provider        TEXT,         -- 'resend', 'twilio', 'supabase_realtime'
  provider_id     TEXT,         -- provider's message/delivery ID
  attempted_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  delivered_at    TIMESTAMPTZ,
  error_message   TEXT,
  retry_count     SMALLINT NOT NULL DEFAULT 0
);

CREATE INDEX idx_delivery_log_notification ON public.notification_delivery_log (notification_id);
CREATE INDEX idx_delivery_log_status ON public.notification_delivery_log (status)
  WHERE status IN ('pending', 'failed');
