-- Migration 001: Extensions, Types, and Core Enums
-- EarlyEd Technologies
-- Run this migration first. All other migrations depend on these types.

-- ============================================================
-- Extensions
-- ============================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "btree_gist";     -- Required for temporal exclusion constraints
CREATE EXTENSION IF NOT EXISTS "pg_trgm";         -- Required for fuzzy text search
CREATE EXTENSION IF NOT EXISTS "unaccent";        -- Required for accent-insensitive search
-- PostGIS is enabled separately in Supabase dashboard (requires Pro+ plan)
-- CREATE EXTENSION IF NOT EXISTS "postgis";

-- ============================================================
-- Enums
-- ============================================================

CREATE TYPE account_status AS ENUM (
  'active',
  'suspended',
  'deactivated',
  'deleted'
);

CREATE TYPE user_role_enum AS ENUM (
  'professional',
  'org_owner',
  'org_manager',
  'recruiter',
  'platform_admin',
  'compliance_reviewer',
  'finance_admin'
);

CREATE TYPE verification_status AS ENUM (
  'unverified',
  'pending',
  'verified',
  'rejected'
);

CREATE TYPE credential_status AS ENUM (
  'draft',
  'submitted',
  'under_review',
  'approved',
  'rejected',
  'expired',
  'renewal_required'
);

CREATE TYPE org_type AS ENUM (
  'childcare_centre',
  'early_learning_centre',
  'school',
  'education_provider',
  'staffing_organisation',
  'other'
);

CREATE TYPE org_member_role AS ENUM (
  'owner',
  'manager',
  'recruiter',
  'viewer'
);

CREATE TYPE org_status AS ENUM (
  'pending_verification',
  'active',
  'suspended',
  'deactivated'
);

CREATE TYPE job_type AS ENUM (
  'permanent',
  'temporary',
  'one_time_shift',
  'recurring_shift',
  'emergency_coverage'
);

CREATE TYPE job_status AS ENUM (
  'draft',
  'published',
  'paused',
  'filled',
  'completed',
  'cancelled',
  'archived'
);

CREATE TYPE shift_status AS ENUM (
  'open',
  'filling',
  'filled',
  'completed',
  'cancelled'
);

CREATE TYPE application_status AS ENUM (
  'pending',
  'shortlisted',
  'accepted',
  'rejected',
  'withdrawn'
);

CREATE TYPE invitation_status AS ENUM (
  'pending',
  'accepted',
  'declined',
  'expired',
  'cancelled'
);

CREATE TYPE booking_status AS ENUM (
  'confirmed',
  'pending_completion',
  'completed',
  'cancelled',
  'no_show',
  'disputed'
);

CREATE TYPE subscription_status AS ENUM (
  'trialing',
  'active',
  'past_due',
  'cancelled',
  'unpaid',
  'paused',
  'incomplete'
);

CREATE TYPE conversation_type AS ENUM (
  'direct',
  'support',
  'admin_broadcast'
);

CREATE TYPE notification_channel AS ENUM (
  'in_app',
  'email',
  'sms'
);

CREATE TYPE delivery_status AS ENUM (
  'pending',
  'sent',
  'delivered',
  'failed',
  'bounced'
);

CREATE TYPE deletion_status AS ENUM (
  'requested',
  'approved',
  'processing',
  'completed',
  'rejected',
  'legal_hold'
);

CREATE TYPE employment_type AS ENUM (
  'full_time',
  'part_time',
  'casual',
  'contract',
  'volunteer'
);

CREATE TYPE scan_status AS ENUM (
  'pending',
  'clean',
  'threat_detected',
  'scan_failed'
);

CREATE TYPE requirement_type AS ENUM (
  'credential',
  'skill',
  'experience',
  'qualification'
);

CREATE TYPE stripe_event_status AS ENUM (
  'processing',
  'processed',
  'failed',
  'skipped'
);

-- ============================================================
-- Helper: updated_at trigger function
-- ============================================================

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- ============================================================
-- Comments
-- ============================================================

COMMENT ON EXTENSION btree_gist IS 'Required for temporal exclusion constraints on bookings';
COMMENT ON EXTENSION pg_trgm IS 'Required for fuzzy full-text search on professional profiles';
