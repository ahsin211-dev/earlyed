-- 0001 — Enumerated types (closed sets). Extensible sets use lookup tables instead.

-- Platform-scoped roles (stored in user_roles). Organization roles live in org_role.
create type app_role as enum (
  'professional',
  'platform_admin',
  'compliance_reviewer',
  'finance_support_admin'
);

create type org_role as enum ('owner', 'manager', 'recruiter');

create type account_status as enum (
  'active', 'suspended', 'deactivated', 'pending_deletion', 'deleted'
);

create type verification_status as enum (
  'unverified', 'pending', 'verified', 'rejected'
);

create type profile_visibility as enum ('private', 'organizations', 'public');

create type org_type as enum (
  'childcare_centre', 'early_learning_centre', 'school',
  'education_provider', 'staffing_organization', 'other'
);

create type credential_status as enum (
  'draft', 'submitted', 'under_review', 'approved', 'rejected', 'expired',
  'renewal_required'
);

create type document_scan_status as enum ('pending', 'clean', 'infected', 'skipped');

create type review_decision as enum ('approved', 'rejected', 'needs_more_info');

create type job_type as enum (
  'permanent', 'temporary', 'one_time_shift', 'recurring_shift', 'emergency_cover'
);

create type job_status as enum (
  'draft', 'published', 'paused', 'filled', 'completed', 'cancelled', 'archived'
);

create type job_visibility as enum ('public', 'private', 'invite_only');

create type application_status as enum (
  'submitted', 'withdrawn', 'shortlisted', 'rejected', 'accepted'
);

create type invitation_status as enum (
  'sent', 'viewed', 'accepted', 'declined', 'expired', 'revoked'
);

create type booking_status as enum (
  'confirmed', 'in_progress', 'completed', 'cancelled', 'no_show', 'disputed'
);

create type conversation_kind as enum ('direct', 'support', 'admin');

create type notification_channel as enum ('in_app', 'email', 'sms');

create type notification_event as enum (
  'application_received', 'invitation_received', 'booking_accepted',
  'booking_declined', 'booking_cancelled', 'schedule_changed',
  'credential_approved', 'credential_rejected', 'credential_expiring',
  'message_received', 'subscription_payment_issue', 'admin_action'
);

create type delivery_status as enum ('queued', 'sent', 'delivered', 'failed', 'skipped');

create type subscription_plan as enum ('trial', 'starter', 'growth', 'enterprise');

create type subscription_status as enum (
  'trialing', 'active', 'past_due', 'canceled', 'incomplete', 'unpaid', 'paused'
);

create type deletion_status as enum (
  'requested', 'pending_deletion', 'completed', 'cancelled', 'on_hold'
);

create type export_scope as enum ('self', 'organization', 'platform');
create type export_status as enum ('requested', 'processing', 'ready', 'failed', 'expired');

create type support_status as enum ('open', 'pending', 'resolved', 'closed');
