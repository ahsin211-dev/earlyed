-- EarlyEd Platform: Extensions and Enum Types
-- Migration: 00001

-- Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "postgis";
CREATE EXTENSION IF NOT EXISTS "btree_gist";

-- Account and role enums
CREATE TYPE account_status AS ENUM (
  'active', 'suspended', 'deactivated', 'pending_deletion'
);

CREATE TYPE app_role AS ENUM (
  'professional',
  'platform_admin',
  'compliance_reviewer',
  'finance_admin'
);

CREATE TYPE org_role AS ENUM (
  'owner', 'manager', 'scheduler', 'member'
);

CREATE TYPE verification_status AS ENUM (
  'unverified', 'pending', 'verified', 'rejected', 'expired'
);

CREATE TYPE credential_status AS ENUM (
  'draft', 'submitted', 'under_review', 'approved', 'rejected', 'expired', 'renewal_required'
);

CREATE TYPE job_status AS ENUM (
  'draft', 'published', 'paused', 'filled', 'completed', 'cancelled', 'archived'
);

CREATE TYPE job_type AS ENUM (
  'permanent', 'temporary', 'shift', 'recurring', 'emergency'
);

CREATE TYPE application_status AS ENUM (
  'pending', 'accepted', 'rejected', 'withdrawn', 'expired'
);

CREATE TYPE invitation_status AS ENUM (
  'pending', 'accepted', 'declined', 'expired', 'cancelled'
);

CREATE TYPE booking_status AS ENUM (
  'confirmed', 'cancelled', 'completed', 'no_show', 'disputed'
);

CREATE TYPE shift_status AS ENUM (
  'open', 'partially_filled', 'filled', 'cancelled', 'completed'
);

CREATE TYPE conversation_type AS ENUM (
  'direct', 'support', 'admin'
);

CREATE TYPE notification_channel AS ENUM (
  'in_app', 'email', 'sms'
);

CREATE TYPE subscription_status AS ENUM (
  'trialing', 'active', 'past_due', 'cancelled', 'unpaid', 'incomplete'
);

CREATE TYPE deletion_request_status AS ENUM (
  'pending', 'confirmed', 'cancelled', 'completed'
);

CREATE TYPE export_status AS ENUM (
  'pending', 'processing', 'ready', 'failed', 'expired'
);

CREATE TYPE support_case_status AS ENUM (
  'open', 'in_progress', 'resolved', 'closed'
);

-- Updated_at trigger function
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;
