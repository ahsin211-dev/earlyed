-- Migration 009: Row-Level Security Policies
-- EarlyEd Technologies
-- This migration enables RLS on all sensitive tables and creates all access policies.
-- Default deny: if no policy matches, access is denied.

-- ============================================================
-- profiles
-- ============================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "profiles_select_own" ON public.profiles
  FOR SELECT USING (id = auth.uid());

CREATE POLICY "profiles_select_admin" ON public.profiles
  FOR SELECT USING (auth.has_role('platform_admin'));

CREATE POLICY "profiles_select_reviewer" ON public.profiles
  FOR SELECT USING (auth.has_role('compliance_reviewer'));

CREATE POLICY "profiles_update_own" ON public.profiles
  FOR UPDATE
  USING (id = auth.uid() AND auth.is_account_active())
  WITH CHECK (id = auth.uid());

CREATE POLICY "profiles_update_admin" ON public.profiles
  FOR UPDATE USING (auth.has_role('platform_admin'));

-- ============================================================
-- user_roles
-- ============================================================

ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "user_roles_select_own" ON public.user_roles
  FOR SELECT USING (user_id = auth.uid());

CREATE POLICY "user_roles_select_admin" ON public.user_roles
  FOR SELECT USING (auth.has_role('platform_admin'));

-- Only platform_admin can insert/update/delete roles (via Edge Functions / stored procedures)
CREATE POLICY "user_roles_write_admin" ON public.user_roles
  FOR ALL USING (auth.has_role('platform_admin'))
  WITH CHECK (auth.has_role('platform_admin'));

-- ============================================================
-- professional_profiles
-- ============================================================

ALTER TABLE public.professional_profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "professional_profiles_own" ON public.professional_profiles
  FOR ALL
  USING (user_id = auth.uid() AND auth.is_account_active())
  WITH CHECK (user_id = auth.uid() AND auth.is_account_active());

CREATE POLICY "professional_profiles_admin_reviewer" ON public.professional_profiles
  FOR SELECT USING (
    auth.has_role('platform_admin') OR auth.has_role('compliance_reviewer')
  );

-- Org users can read public fields through the public_professional_profiles VIEW
-- Direct table access limited to own profile + admin/reviewer

-- ============================================================
-- professional_skills, professional_languages, professional_references
-- ============================================================

ALTER TABLE public.professional_skills ENABLE ROW LEVEL SECURITY;

CREATE POLICY "professional_skills_own" ON public.professional_skills
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.professional_profiles pp
      WHERE pp.id = professional_id AND pp.user_id = auth.uid()
    )
  );

CREATE POLICY "professional_skills_admin" ON public.professional_skills
  FOR SELECT USING (auth.has_role('platform_admin') OR auth.has_role('compliance_reviewer'));

ALTER TABLE public.professional_languages ENABLE ROW LEVEL SECURITY;

CREATE POLICY "professional_languages_own" ON public.professional_languages
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.professional_profiles pp
      WHERE pp.id = professional_id AND pp.user_id = auth.uid()
    )
  );

CREATE POLICY "professional_languages_admin" ON public.professional_languages
  FOR SELECT USING (auth.has_role('platform_admin') OR auth.has_role('compliance_reviewer'));

ALTER TABLE public.professional_references ENABLE ROW LEVEL SECURITY;

CREATE POLICY "professional_references_own" ON public.professional_references
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.professional_profiles pp
      WHERE pp.id = professional_id AND pp.user_id = auth.uid()
    )
  );

CREATE POLICY "professional_references_admin" ON public.professional_references
  FOR SELECT USING (auth.has_role('platform_admin') OR auth.has_role('compliance_reviewer'));

-- ============================================================
-- organisations
-- ============================================================

ALTER TABLE public.organisations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "organisations_select_public" ON public.organisations
  FOR SELECT USING (status = 'active' AND verified_at IS NOT NULL);

CREATE POLICY "organisations_select_member" ON public.organisations
  FOR SELECT USING (auth.is_org_member(id));

CREATE POLICY "organisations_select_admin" ON public.organisations
  FOR SELECT USING (
    auth.has_role('platform_admin') OR auth.has_role('finance_admin')
  );

CREATE POLICY "organisations_update_owner" ON public.organisations
  FOR UPDATE
  USING (auth.is_org_member(id, 'owner') AND auth.is_account_active())
  WITH CHECK (auth.is_org_member(id, 'owner'));

CREATE POLICY "organisations_update_admin" ON public.organisations
  FOR UPDATE USING (auth.has_role('platform_admin'));

CREATE POLICY "organisations_insert_authenticated" ON public.organisations
  FOR INSERT WITH CHECK (
    auth.uid() IS NOT NULL AND auth.is_account_active()
    AND created_by = auth.uid()
  );

-- ============================================================
-- organisation_members
-- ============================================================

ALTER TABLE public.organisation_members ENABLE ROW LEVEL SECURITY;

CREATE POLICY "org_members_select_own" ON public.organisation_members
  FOR SELECT USING (user_id = auth.uid());

CREATE POLICY "org_members_select_org_member" ON public.organisation_members
  FOR SELECT USING (auth.is_org_member(organisation_id));

CREATE POLICY "org_members_select_admin" ON public.organisation_members
  FOR SELECT USING (auth.has_role('platform_admin'));

CREATE POLICY "org_members_write_owner" ON public.organisation_members
  FOR ALL
  USING (auth.is_org_member(organisation_id, 'owner') AND auth.is_account_active())
  WITH CHECK (auth.is_org_member(organisation_id, 'owner'));

CREATE POLICY "org_members_write_admin" ON public.organisation_members
  FOR ALL USING (auth.has_role('platform_admin'));

-- ============================================================
-- organisation_locations
-- ============================================================

ALTER TABLE public.organisation_locations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "org_locations_select_public" ON public.organisation_locations
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.organisations o
      WHERE o.id = organisation_id AND o.status = 'active'
    )
  );

CREATE POLICY "org_locations_write_member" ON public.organisation_locations
  FOR ALL
  USING (auth.is_org_member(organisation_id, 'manager') AND auth.is_account_active())
  WITH CHECK (auth.is_org_member(organisation_id, 'manager'));

-- ============================================================
-- credentials
-- ============================================================

ALTER TABLE public.credentials ENABLE ROW LEVEL SECURITY;

CREATE POLICY "credentials_own" ON public.credentials
  FOR ALL
  USING (professional_id = auth.uid() AND auth.is_account_active())
  WITH CHECK (professional_id = auth.uid() AND auth.is_account_active());

CREATE POLICY "credentials_reviewer_admin" ON public.credentials
  FOR SELECT USING (
    auth.has_role('compliance_reviewer') OR auth.has_role('platform_admin')
  );

-- ============================================================
-- credential_documents
-- ============================================================

ALTER TABLE public.credential_documents ENABLE ROW LEVEL SECURITY;

CREATE POLICY "credential_docs_own_select" ON public.credential_documents
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.credentials c
      WHERE c.id = credential_id AND c.professional_id = auth.uid()
    )
  );

CREATE POLICY "credential_docs_own_insert" ON public.credential_documents
  FOR INSERT WITH CHECK (
    auth.is_account_active()
    AND EXISTS (
      SELECT 1 FROM public.credentials c
      WHERE c.id = credential_id AND c.professional_id = auth.uid()
    )
  );

CREATE POLICY "credential_docs_reviewer_admin" ON public.credential_documents
  FOR SELECT USING (
    auth.has_role('compliance_reviewer') OR auth.has_role('platform_admin')
  );

-- ============================================================
-- verification_reviews
-- ============================================================

ALTER TABLE public.verification_reviews ENABLE ROW LEVEL SECURITY;

CREATE POLICY "verification_reviews_own_credential" ON public.verification_reviews
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.credentials c
      WHERE c.id = credential_id AND c.professional_id = auth.uid()
    )
  );

CREATE POLICY "verification_reviews_reviewer_admin" ON public.verification_reviews
  FOR ALL USING (
    auth.has_role('compliance_reviewer') OR auth.has_role('platform_admin')
  );

-- ============================================================
-- jobs
-- ============================================================

ALTER TABLE public.jobs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "jobs_select_published" ON public.jobs
  FOR SELECT USING (status = 'published' AND auth.uid() IS NOT NULL);

CREATE POLICY "jobs_select_own_org" ON public.jobs
  FOR SELECT USING (auth.is_org_member(organisation_id));

CREATE POLICY "jobs_select_admin" ON public.jobs
  FOR SELECT USING (auth.has_role('platform_admin'));

CREATE POLICY "jobs_write_recruiter" ON public.jobs
  FOR ALL
  USING (
    auth.is_org_member(organisation_id, 'recruiter') AND auth.is_account_active()
  )
  WITH CHECK (
    auth.is_org_member(organisation_id, 'recruiter') AND auth.is_account_active()
  );

CREATE POLICY "jobs_write_admin" ON public.jobs
  FOR ALL USING (auth.has_role('platform_admin'));

-- ============================================================
-- shifts
-- ============================================================

ALTER TABLE public.shifts ENABLE ROW LEVEL SECURITY;

CREATE POLICY "shifts_select_published" ON public.shifts
  FOR SELECT USING (
    status IN ('open', 'filling') AND auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.jobs j
      WHERE j.id = job_id AND j.status = 'published'
    )
  );

CREATE POLICY "shifts_select_own_org" ON public.shifts
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.jobs j
      WHERE j.id = job_id AND auth.is_org_member(j.organisation_id)
    )
  );

CREATE POLICY "shifts_select_admin" ON public.shifts
  FOR SELECT USING (auth.has_role('platform_admin'));

CREATE POLICY "shifts_write_recruiter" ON public.shifts
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.jobs j
      WHERE j.id = job_id AND auth.is_org_member(j.organisation_id, 'recruiter')
    ) AND auth.is_account_active()
  );

CREATE POLICY "shifts_write_admin" ON public.shifts
  FOR ALL USING (auth.has_role('platform_admin'));

-- ============================================================
-- applications
-- ============================================================

ALTER TABLE public.applications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "applications_own_professional" ON public.applications
  FOR ALL
  USING (professional_id = auth.uid() AND auth.is_account_active())
  WITH CHECK (professional_id = auth.uid() AND auth.is_account_active());

CREATE POLICY "applications_select_org" ON public.applications
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.jobs j
      WHERE j.id = job_id AND auth.is_org_member(j.organisation_id)
    )
  );

CREATE POLICY "applications_update_org_reviewer" ON public.applications
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.jobs j
      WHERE j.id = job_id AND auth.is_org_member(j.organisation_id, 'recruiter')
    ) AND auth.is_account_active()
  );

CREATE POLICY "applications_admin" ON public.applications
  FOR ALL USING (auth.has_role('platform_admin'));

-- ============================================================
-- invitations
-- ============================================================

ALTER TABLE public.invitations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "invitations_select_professional" ON public.invitations
  FOR SELECT USING (professional_id = auth.uid());

CREATE POLICY "invitations_update_professional" ON public.invitations
  FOR UPDATE
  USING (professional_id = auth.uid() AND auth.is_account_active())
  WITH CHECK (professional_id = auth.uid());

CREATE POLICY "invitations_org_all" ON public.invitations
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.jobs j
      WHERE j.id = job_id AND auth.is_org_member(j.organisation_id, 'recruiter')
    ) AND auth.is_account_active()
  );

CREATE POLICY "invitations_admin" ON public.invitations
  FOR ALL USING (auth.has_role('platform_admin'));

-- ============================================================
-- bookings
-- ============================================================

ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;

CREATE POLICY "bookings_select_professional" ON public.bookings
  FOR SELECT USING (professional_id = auth.uid());

CREATE POLICY "bookings_select_org" ON public.bookings
  FOR SELECT USING (auth.is_org_member(organisation_id));

CREATE POLICY "bookings_select_admin" ON public.bookings
  FOR SELECT USING (
    auth.has_role('platform_admin') OR auth.has_role('finance_admin')
  );

-- UPDATE only (for status changes like cancellation, completion)
CREATE POLICY "bookings_update_professional" ON public.bookings
  FOR UPDATE
  USING (professional_id = auth.uid() AND auth.is_account_active()
         AND status IN ('confirmed'))
  WITH CHECK (professional_id = auth.uid());

CREATE POLICY "bookings_update_org" ON public.bookings
  FOR UPDATE
  USING (auth.is_org_member(organisation_id, 'recruiter') AND auth.is_account_active());

CREATE POLICY "bookings_admin" ON public.bookings
  FOR ALL USING (auth.has_role('platform_admin'));

-- INSERT is blocked for all non-admin users; Edge Function uses service-role
CREATE POLICY "bookings_no_direct_insert" ON public.bookings
  FOR INSERT WITH CHECK (auth.has_role('platform_admin'));

-- ============================================================
-- availability_rules / availability_exceptions
-- ============================================================

ALTER TABLE public.availability_rules ENABLE ROW LEVEL SECURITY;

CREATE POLICY "availability_rules_own" ON public.availability_rules
  FOR ALL
  USING (professional_id = auth.uid() AND auth.is_account_active())
  WITH CHECK (professional_id = auth.uid());

CREATE POLICY "availability_rules_admin" ON public.availability_rules
  FOR SELECT USING (auth.has_role('platform_admin'));

-- Org users can view availability only via Edge Function / RPC that checks booking context
-- Direct table SELECT denied for org users

ALTER TABLE public.availability_exceptions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "availability_exceptions_own" ON public.availability_exceptions
  FOR ALL
  USING (professional_id = auth.uid() AND auth.is_account_active())
  WITH CHECK (professional_id = auth.uid());

CREATE POLICY "availability_exceptions_admin" ON public.availability_exceptions
  FOR SELECT USING (auth.has_role('platform_admin'));

-- ============================================================
-- conversations / messages
-- ============================================================

ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "conversations_participant" ON public.conversations
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.conversation_members cm
      WHERE cm.conversation_id = id
        AND cm.user_id = auth.uid()
        AND cm.left_at IS NULL
    )
  );

CREATE POLICY "conversations_admin" ON public.conversations
  FOR ALL USING (auth.has_role('platform_admin'));

ALTER TABLE public.conversation_members ENABLE ROW LEVEL SECURITY;

CREATE POLICY "conv_members_participant" ON public.conversation_members
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.conversation_members cm2
      WHERE cm2.conversation_id = conversation_id
        AND cm2.user_id = auth.uid()
    )
  );

CREATE POLICY "conv_members_own_update" ON public.conversation_members
  FOR UPDATE
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "conv_members_admin" ON public.conversation_members
  FOR ALL USING (auth.has_role('platform_admin'));

ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

CREATE POLICY "messages_participant_select" ON public.messages
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.conversation_members cm
      WHERE cm.conversation_id = messages.conversation_id
        AND cm.user_id = auth.uid()
        AND cm.left_at IS NULL
    )
  );

CREATE POLICY "messages_participant_insert" ON public.messages
  FOR INSERT WITH CHECK (
    sender_id = auth.uid()
    AND auth.is_account_active()
    AND EXISTS (
      SELECT 1 FROM public.conversation_members cm
      WHERE cm.conversation_id = messages.conversation_id
        AND cm.user_id = auth.uid()
        AND cm.left_at IS NULL
    )
  );

CREATE POLICY "messages_own_soft_delete" ON public.messages
  FOR UPDATE
  USING (sender_id = auth.uid())
  WITH CHECK (sender_id = auth.uid() AND is_deleted = TRUE AND body IS NULL);

CREATE POLICY "messages_admin" ON public.messages
  FOR ALL USING (auth.has_role('platform_admin'));

-- ============================================================
-- notifications
-- ============================================================

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "notifications_own" ON public.notifications
  FOR ALL
  USING (recipient_id = auth.uid())
  WITH CHECK (recipient_id = auth.uid());

CREATE POLICY "notifications_admin" ON public.notifications
  FOR ALL USING (auth.has_role('platform_admin'));

ALTER TABLE public.notification_preferences ENABLE ROW LEVEL SECURITY;

CREATE POLICY "notification_prefs_own" ON public.notification_preferences
  FOR ALL
  USING (user_id = auth.uid() AND auth.is_account_active())
  WITH CHECK (user_id = auth.uid());

-- ============================================================
-- subscriptions
-- ============================================================

ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "subscriptions_select_org_owner" ON public.subscriptions
  FOR SELECT USING (auth.is_org_member(organisation_id, 'owner'));

CREATE POLICY "subscriptions_select_admin" ON public.subscriptions
  FOR SELECT USING (
    auth.has_role('platform_admin') OR auth.has_role('finance_admin')
  );

-- No direct writes by any user — only stripe-webhook Edge Function via service-role
CREATE POLICY "subscriptions_no_direct_write" ON public.subscriptions
  FOR INSERT WITH CHECK (false);

CREATE POLICY "subscriptions_no_direct_update" ON public.subscriptions
  FOR UPDATE USING (false);

-- ============================================================
-- audit_logs
-- ============================================================

ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "audit_logs_select_own_limited" ON public.audit_logs
  FOR SELECT USING (
    actor_id = auth.uid()
    AND action IN ('login_success', 'password_changed', 'profile_updated',
                   'credential_submitted', 'booking_created', 'booking_cancelled')
  );

CREATE POLICY "audit_logs_select_admin" ON public.audit_logs
  FOR SELECT USING (auth.has_role('platform_admin'));

-- All INSERT/UPDATE/DELETE blocked via RLS (Edge Functions use service-role which bypasses RLS)
CREATE POLICY "audit_logs_no_insert" ON public.audit_logs
  FOR INSERT WITH CHECK (false);

CREATE POLICY "audit_logs_no_update" ON public.audit_logs
  FOR UPDATE USING (false);

CREATE POLICY "audit_logs_no_delete" ON public.audit_logs
  FOR DELETE USING (false);

-- ============================================================
-- deletion_requests
-- ============================================================

ALTER TABLE public.deletion_requests ENABLE ROW LEVEL SECURITY;

CREATE POLICY "deletion_requests_own" ON public.deletion_requests
  FOR SELECT USING (user_id = auth.uid());

CREATE POLICY "deletion_requests_own_insert" ON public.deletion_requests
  FOR INSERT WITH CHECK (
    user_id = auth.uid() AND auth.is_account_active()
    AND NOT EXISTS (
      SELECT 1 FROM public.deletion_requests
      WHERE user_id = auth.uid() AND status NOT IN ('rejected', 'completed')
    )
  );

CREATE POLICY "deletion_requests_admin" ON public.deletion_requests
  FOR ALL USING (auth.has_role('platform_admin'));

-- ============================================================
-- support_cases
-- ============================================================

ALTER TABLE public.support_cases ENABLE ROW LEVEL SECURITY;

CREATE POLICY "support_cases_own" ON public.support_cases
  FOR SELECT USING (reporter_id = auth.uid());

CREATE POLICY "support_cases_own_insert" ON public.support_cases
  FOR INSERT WITH CHECK (reporter_id = auth.uid() AND auth.is_account_active());

CREATE POLICY "support_cases_admin" ON public.support_cases
  FOR ALL USING (
    auth.has_role('platform_admin') OR auth.has_role('finance_admin')
  );

-- ============================================================
-- saved_searches
-- ============================================================

ALTER TABLE public.saved_searches ENABLE ROW LEVEL SECURITY;

CREATE POLICY "saved_searches_own" ON public.saved_searches
  FOR ALL
  USING (user_id = auth.uid() AND auth.is_account_active())
  WITH CHECK (user_id = auth.uid());

-- ============================================================
-- credential_types (public read, admin write)
-- ============================================================

ALTER TABLE public.credential_types ENABLE ROW LEVEL SECURITY;

CREATE POLICY "credential_types_select_authenticated" ON public.credential_types
  FOR SELECT USING (auth.uid() IS NOT NULL AND is_active = TRUE);

CREATE POLICY "credential_types_admin" ON public.credential_types
  FOR ALL USING (auth.has_role('platform_admin'));
