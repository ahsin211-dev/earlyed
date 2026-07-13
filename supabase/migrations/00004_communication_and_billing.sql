-- EarlyEd Platform: Communication, Notifications, Billing, Admin
-- Migration: 00004

CREATE TABLE conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  type conversation_type NOT NULL DEFAULT 'direct',
  context_type text,
  context_id uuid,
  subject text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER conversations_updated_at
  BEFORE UPDATE ON conversations FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE conversation_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  last_read_at timestamptz,
  joined_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (conversation_id, user_id)
);

CREATE INDEX idx_conversation_members_user ON conversation_members(user_id);

CREATE TABLE messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES profiles(id),
  body text NOT NULL,
  deleted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_messages_conversation ON messages(conversation_id, created_at);

CREATE TABLE message_attachments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  message_id uuid NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
  storage_path text NOT NULL,
  original_filename text,
  mime_type text NOT NULL,
  file_size_bytes integer NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  event_type text NOT NULL,
  title text NOT NULL,
  body text,
  payload jsonb DEFAULT '{}',
  read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_notifications_user_unread ON notifications(user_id) WHERE read_at IS NULL;

CREATE TABLE notification_preferences (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  event_type text NOT NULL,
  in_app boolean NOT NULL DEFAULT true,
  email boolean NOT NULL DEFAULT true,
  sms boolean NOT NULL DEFAULT false,
  UNIQUE (user_id, event_type)
);

CREATE TABLE notification_deliveries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  notification_id uuid NOT NULL REFERENCES notifications(id) ON DELETE CASCADE,
  channel notification_channel NOT NULL,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'sent', 'failed', 'skipped')),
  attempts integer NOT NULL DEFAULT 0,
  last_attempt_at timestamptz,
  error_message text,
  idempotency_key text UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Billing
CREATE TABLE subscription_plans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stripe_product_id text NOT NULL,
  stripe_price_id_monthly text,
  stripe_price_id_annual text,
  name text NOT NULL,
  description text,
  features jsonb NOT NULL DEFAULT '{}',
  is_active boolean NOT NULL DEFAULT true,
  sort_order integer DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL UNIQUE REFERENCES organizations(id),
  plan_id uuid REFERENCES subscription_plans(id),
  stripe_customer_id text NOT NULL,
  stripe_subscription_id text UNIQUE,
  status subscription_status NOT NULL DEFAULT 'incomplete',
  trial_ends_at timestamptz,
  current_period_start timestamptz,
  current_period_end timestamptz,
  cancel_at_period_end boolean NOT NULL DEFAULT false,
  cancelled_at timestamptz,
  synced_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER subscriptions_updated_at
  BEFORE UPDATE ON subscriptions FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE stripe_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  stripe_event_id text NOT NULL UNIQUE,
  event_type text NOT NULL,
  payload jsonb NOT NULL,
  processed_at timestamptz,
  processing_result text CHECK (processing_result IN ('success', 'error', 'skipped')),
  error_message text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_stripe_events_type ON stripe_events(event_type, created_at DESC);

-- Admin / compliance
CREATE TABLE deletion_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES profiles(id),
  status deletion_request_status NOT NULL DEFAULT 'pending',
  reason text,
  requested_at timestamptz NOT NULL DEFAULT now(),
  confirmed_at timestamptz,
  scheduled_deletion_at timestamptz,
  completed_at timestamptz,
  cancelled_at timestamptz
);

CREATE TABLE data_exports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES profiles(id),
  status export_status NOT NULL DEFAULT 'pending',
  storage_path text,
  expires_at timestamptz,
  error_message text,
  created_at timestamptz NOT NULL DEFAULT now(),
  completed_at timestamptz
);

CREATE TABLE support_cases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES profiles(id),
  assigned_to uuid REFERENCES profiles(id),
  subject text NOT NULL,
  description text,
  status support_case_status NOT NULL DEFAULT 'open',
  priority text DEFAULT 'normal',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE platform_config (
  key text PRIMARY KEY,
  value jsonb NOT NULL,
  updated_by uuid REFERENCES profiles(id),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Feature gating
CREATE OR REPLACE FUNCTION org_has_active_subscription(p_org_id uuid)
RETURNS boolean AS $$
  SELECT EXISTS (
    SELECT 1 FROM subscriptions
    WHERE organization_id = p_org_id
    AND status IN ('active', 'trialing')
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION org_has_feature(p_org_id uuid, p_feature text)
RETURNS boolean AS $$
  SELECT EXISTS (
    SELECT 1
    FROM subscriptions s
    JOIN subscription_plans p ON p.id = s.plan_id
    WHERE s.organization_id = p_org_id
    AND s.status IN ('active', 'trialing')
    AND (
      (p.features ->> p_feature)::boolean = true
      OR (p.features ->> p_feature)::integer = -1
    )
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

-- Stripe webhook processing helper
CREATE OR REPLACE FUNCTION process_stripe_event(
  p_stripe_event_id text,
  p_event_type text,
  p_payload jsonb
)
RETURNS text AS $$
DECLARE
  v_event_id uuid;
  v_sub_data jsonb;
  v_org_id uuid;
  v_customer_id text;
  v_subscription_id text;
  v_status text;
BEGIN
  INSERT INTO stripe_events (stripe_event_id, event_type, payload)
  VALUES (p_stripe_event_id, p_event_type, p_payload)
  ON CONFLICT (stripe_event_id) DO NOTHING
  RETURNING id INTO v_event_id;

  IF v_event_id IS NULL THEN
    RETURN 'skipped_duplicate';
  END IF;

  IF p_event_type IN ('customer.subscription.created', 'customer.subscription.updated', 'customer.subscription.deleted') THEN
    v_sub_data := p_payload -> 'data' -> 'object';
    v_customer_id := v_sub_data ->> 'customer';
    v_subscription_id := v_sub_data ->> 'id';
    v_status := v_sub_data ->> 'status';

    UPDATE subscriptions SET
      stripe_subscription_id = v_subscription_id,
      status = v_status::subscription_status,
      current_period_start = to_timestamp((v_sub_data ->> 'current_period_start')::bigint),
      current_period_end = to_timestamp((v_sub_data ->> 'current_period_end')::bigint),
      cancel_at_period_end = COALESCE((v_sub_data ->> 'cancel_at_period_end')::boolean, false),
      synced_at = now(),
      updated_at = now()
    WHERE stripe_customer_id = v_customer_id;

    IF p_event_type = 'customer.subscription.deleted' THEN
      UPDATE subscriptions SET status = 'cancelled', cancelled_at = now()
      WHERE stripe_subscription_id = v_subscription_id;
    END IF;
  END IF;

  UPDATE stripe_events SET
    processed_at = now(),
    processing_result = 'success'
  WHERE stripe_event_id = p_stripe_event_id;

  RETURN 'success';
EXCEPTION WHEN OTHERS THEN
  UPDATE stripe_events SET
    processed_at = now(),
    processing_result = 'error',
    error_message = SQLERRM
  WHERE stripe_event_id = p_stripe_event_id;
  RETURN 'error';
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;
