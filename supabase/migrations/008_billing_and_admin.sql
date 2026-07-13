-- Migration 008: Billing, Audit Logs, and Admin Tables
-- EarlyEd Technologies

-- ============================================================
-- subscriptions
-- ============================================================

CREATE TABLE public.subscriptions (
  id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id         UUID NOT NULL UNIQUE REFERENCES public.organisations(id) ON DELETE CASCADE,
  stripe_customer_id      TEXT NOT NULL,
  stripe_subscription_id  TEXT UNIQUE,
  stripe_price_id         TEXT,
  plan                    TEXT NOT NULL DEFAULT 'free',
  status                  subscription_status NOT NULL DEFAULT 'trialing',
  trial_ends_at           TIMESTAMPTZ,
  current_period_end      TIMESTAMPTZ,
  cancel_at               TIMESTAMPTZ,
  cancelled_at            TIMESTAMPTZ,
  created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER set_subscriptions_updated_at
  BEFORE UPDATE ON public.subscriptions
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_subscriptions_org ON public.subscriptions (organisation_id);
CREATE INDEX idx_subscriptions_stripe_sub ON public.subscriptions (stripe_subscription_id)
  WHERE stripe_subscription_id IS NOT NULL;
CREATE INDEX idx_subscriptions_status ON public.subscriptions (status);

COMMENT ON TABLE public.subscriptions IS
  'Organisation subscription state. Only updated by the stripe-webhook Edge Function. '
  'Never allow client-side writes. Subscription status must come from verified Stripe events.';

-- ============================================================
-- stripe_events (idempotency log)
-- ============================================================

CREATE TABLE public.stripe_events (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  stripe_event_id     TEXT NOT NULL UNIQUE,
  event_type          TEXT NOT NULL,
  processing_status   stripe_event_status NOT NULL DEFAULT 'processing',
  raw_payload         JSONB,
  processed_at        TIMESTAMPTZ,
  error_message       TEXT,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_stripe_events_status ON public.stripe_events (processing_status)
  WHERE processing_status IN ('processing', 'failed');

COMMENT ON TABLE public.stripe_events IS
  'Idempotency log for Stripe webhook events. Prevents double-processing of events.';

-- ============================================================
-- audit_logs (append-only, no UPDATE or DELETE)
-- ============================================================

CREATE TABLE public.audit_logs (
  id              BIGSERIAL PRIMARY KEY,
  actor_id        UUID REFERENCES public.profiles(id),   -- null for system actions
  action          TEXT NOT NULL,
  resource_type   TEXT NOT NULL,
  resource_id     TEXT,          -- UUID as text (or other identifier)
  metadata        JSONB NOT NULL DEFAULT '{}',
  ip_address      INET,
  user_agent      TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Partition audit_logs by month for performance at scale (simplified version for initial release)
-- In Phase 4, convert to time-based partitioning using pg_partman

CREATE INDEX idx_audit_logs_actor ON public.audit_logs (actor_id, created_at DESC);
CREATE INDEX idx_audit_logs_action ON public.audit_logs (action, created_at DESC);
CREATE INDEX idx_audit_logs_resource ON public.audit_logs (resource_type, resource_id, created_at DESC);
CREATE INDEX idx_audit_logs_created_at ON public.audit_logs (created_at DESC);

COMMENT ON TABLE public.audit_logs IS
  'Immutable audit log. RLS prevents all INSERT/UPDATE/DELETE for normal users. '
  'Written only by SECURITY DEFINER functions and the service-role client in Edge Functions.';

-- ============================================================
-- deletion_requests
-- ============================================================

CREATE TABLE public.deletion_requests (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL UNIQUE REFERENCES public.profiles(id),
  requested_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  reason          TEXT,
  status          deletion_status NOT NULL DEFAULT 'requested',
  legal_hold      BOOLEAN NOT NULL DEFAULT FALSE,
  legal_hold_reason TEXT,
  approved_at     TIMESTAMPTZ,
  approved_by     UUID REFERENCES public.profiles(id),
  completed_at    TIMESTAMPTZ,
  rejection_reason TEXT,
  scheduled_for   TIMESTAMPTZ,  -- when deletion/anonymization will execute
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_deletion_requests_status ON public.deletion_requests (status);

-- ============================================================
-- data_exports (GDPR/privacy export requests)
-- ============================================================

CREATE TABLE public.data_exports (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  requested_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at    TIMESTAMPTZ,
  status          TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'processing', 'completed', 'failed')),
  storage_path    TEXT,
  expires_at      TIMESTAMPTZ,
  download_count  SMALLINT NOT NULL DEFAULT 0,
  error_message   TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_data_exports_user ON public.data_exports (user_id);
CREATE INDEX idx_data_exports_status ON public.data_exports (status)
  WHERE status IN ('pending', 'processing');

-- ============================================================
-- support_cases
-- ============================================================

CREATE TABLE public.support_cases (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id     UUID NOT NULL REFERENCES public.profiles(id),
  organisation_id UUID REFERENCES public.organisations(id),
  subject         TEXT NOT NULL,
  body            TEXT NOT NULL,
  status          TEXT NOT NULL DEFAULT 'open'
                    CHECK (status IN ('open', 'in_progress', 'resolved', 'closed')),
  priority        TEXT NOT NULL DEFAULT 'normal'
                    CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
  assigned_to     UUID REFERENCES public.profiles(id),
  resolved_at     TIMESTAMPTZ,
  resolution_note TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER set_support_cases_updated_at
  BEFORE UPDATE ON public.support_cases
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_support_cases_reporter ON public.support_cases (reporter_id);
CREATE INDEX idx_support_cases_status ON public.support_cases (status, priority);
CREATE INDEX idx_support_cases_assigned ON public.support_cases (assigned_to)
  WHERE status IN ('open', 'in_progress');

-- ============================================================
-- saved_searches
-- ============================================================

CREATE TABLE public.saved_searches (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  name            TEXT NOT NULL,
  search_type     TEXT NOT NULL CHECK (search_type IN ('professionals', 'jobs', 'shifts')),
  filters         JSONB NOT NULL DEFAULT '{}',
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_saved_searches_user ON public.saved_searches (user_id);

-- ============================================================
-- Materialized view: admin reporting summary
-- Refreshed by cron Edge Function
-- ============================================================

CREATE MATERIALIZED VIEW public.platform_stats AS
SELECT
  (SELECT COUNT(*) FROM public.profiles WHERE account_status = 'active') AS total_active_users,
  (SELECT COUNT(*) FROM public.professional_profiles WHERE verification_status = 'verified') AS verified_professionals,
  (SELECT COUNT(*) FROM public.organisations WHERE status = 'active') AS active_organisations,
  (SELECT COUNT(*) FROM public.jobs WHERE status = 'published') AS published_jobs,
  (SELECT COUNT(*) FROM public.bookings WHERE status = 'confirmed') AS active_bookings,
  (SELECT COUNT(*) FROM public.bookings WHERE status = 'completed') AS completed_bookings,
  (SELECT COUNT(*) FROM public.credentials WHERE status = 'under_review') AS pending_credential_reviews,
  NOW() AS refreshed_at;

CREATE UNIQUE INDEX idx_platform_stats_singleton ON public.platform_stats (refreshed_at);

-- Refresh function (called by pg_cron or Edge Fn)
CREATE OR REPLACE FUNCTION public.refresh_platform_stats()
RETURNS VOID
LANGUAGE sql
SECURITY DEFINER
AS $$
  REFRESH MATERIALIZED VIEW CONCURRENTLY public.platform_stats;
$$;
