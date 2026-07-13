-- EarlyEd Platform: Row-Level Security Policies
-- Migration: 00005

-- Enable RLS on all sensitive tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE consent_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE professional_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE professional_skills ENABLE ROW LEVEL SECURITY;
ALTER TABLE organizations ENABLE ROW LEVEL SECURITY;
ALTER TABLE organization_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE organization_locations ENABLE ROW LEVEL SECURITY;
ALTER TABLE credentials ENABLE ROW LEVEL SECURITY;
ALTER TABLE credential_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE verification_reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE shifts ENABLE ROW LEVEL SECURITY;
ALTER TABLE job_requirements ENABLE ROW LEVEL SECURITY;
ALTER TABLE applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE availability_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE availability_exceptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE saved_searches ENABLE ROW LEVEL SECURITY;
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE conversation_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE message_attachments ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscription_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE stripe_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE deletion_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE data_exports ENABLE ROW LEVEL SECURITY;
ALTER TABLE support_cases ENABLE ROW LEVEL SECURITY;

-- Profiles
CREATE POLICY profiles_select ON profiles FOR SELECT USING (
  is_account_active() AND (id = auth.uid() OR is_platform_admin() OR is_finance_admin())
);

CREATE POLICY profiles_update_own ON profiles FOR UPDATE USING (
  id = auth.uid() AND is_account_active()
) WITH CHECK (id = auth.uid());

-- User roles (read own; admin manages)
CREATE POLICY user_roles_select ON user_roles FOR SELECT USING (
  user_id = auth.uid() OR is_platform_admin()
);

-- Professional profiles
CREATE POLICY professional_profiles_select ON professional_profiles FOR SELECT USING (
  is_account_active() AND (
    user_id = auth.uid()
    OR (verification_status = 'verified' AND is_public = true)
    OR is_platform_admin()
    OR is_compliance_reviewer()
  )
);

CREATE POLICY professional_profiles_insert ON professional_profiles FOR INSERT WITH CHECK (
  user_id = auth.uid() AND is_account_active()
);

CREATE POLICY professional_profiles_update ON professional_profiles FOR UPDATE USING (
  user_id = auth.uid() AND is_account_active()
) WITH CHECK (user_id = auth.uid());

-- Organizations
CREATE POLICY organizations_select ON organizations FOR SELECT USING (
  is_account_active() AND (
    is_org_member(id) OR is_platform_admin() OR is_finance_admin() OR is_compliance_reviewer()
  )
);

CREATE POLICY organizations_insert ON organizations FOR INSERT WITH CHECK (
  is_account_active()
);

CREATE POLICY organizations_update ON organizations FOR UPDATE USING (
  is_account_active() AND (has_org_role(id, ARRAY['owner', 'manager']::org_role[]) OR is_platform_admin())
);

-- Organization members
CREATE POLICY org_members_select ON organization_members FOR SELECT USING (
  is_account_active() AND (is_org_member(organization_id) OR is_platform_admin())
);

CREATE POLICY org_members_manage ON organization_members FOR ALL USING (
  is_account_active() AND (has_org_role(organization_id, ARRAY['owner', 'manager']::org_role[]) OR is_platform_admin())
);

-- Organization locations
CREATE POLICY org_locations_select ON organization_locations FOR SELECT USING (
  is_account_active() AND (is_org_member(organization_id) OR is_platform_admin())
);

CREATE POLICY org_locations_manage ON organization_locations FOR ALL USING (
  is_account_active() AND has_org_role(organization_id, ARRAY['owner', 'manager']::org_role[])
);

-- Credentials
CREATE POLICY credentials_select ON credentials FOR SELECT USING (
  is_account_active() AND (
    professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
    OR is_compliance_reviewer()
    OR is_platform_admin()
  )
);

CREATE POLICY credentials_manage_own ON credentials FOR ALL USING (
  is_account_active() AND
  professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
);

-- Credential documents (metadata only; files via signed URL)
CREATE POLICY credential_docs_select ON credential_documents FOR SELECT USING (
  is_account_active() AND (
    credential_id IN (
      SELECT c.id FROM credentials c
      JOIN professional_profiles pp ON pp.id = c.professional_id
      WHERE pp.user_id = auth.uid()
    )
    OR is_compliance_reviewer()
    OR is_platform_admin()
  )
);

-- Verification reviews (reviewers insert; owners read own)
CREATE POLICY verification_reviews_select ON verification_reviews FOR SELECT USING (
  is_account_active() AND (
    is_compliance_reviewer() OR is_platform_admin()
    OR credential_id IN (
      SELECT c.id FROM credentials c
      JOIN professional_profiles pp ON pp.id = c.professional_id
      WHERE pp.user_id = auth.uid()
    )
  )
);

CREATE POLICY verification_reviews_insert ON verification_reviews FOR INSERT WITH CHECK (
  is_compliance_reviewer() AND reviewer_id = auth.uid()
);

-- Audit logs (admin read only; no user write policies)
CREATE POLICY audit_logs_select ON audit_logs FOR SELECT USING (
  is_platform_admin() OR is_finance_admin() OR is_compliance_reviewer()
);

-- Jobs
CREATE POLICY jobs_select ON jobs FOR SELECT USING (
  is_account_active() AND (
    status = 'published'
    OR is_org_member(organization_id)
    OR is_platform_admin()
  )
);

CREATE POLICY jobs_manage ON jobs FOR ALL USING (
  is_account_active() AND (
    has_org_role(organization_id, ARRAY['owner', 'manager', 'scheduler']::org_role[])
    OR is_platform_admin()
  )
);

-- Shifts
CREATE POLICY shifts_select ON shifts FOR SELECT USING (
  is_account_active() AND (
    EXISTS (
      SELECT 1 FROM jobs j WHERE j.id = shifts.job_id
      AND (j.status = 'published' OR is_org_member(j.organization_id) OR is_platform_admin())
    )
  )
);

CREATE POLICY shifts_manage ON shifts FOR ALL USING (
  is_account_active() AND EXISTS (
    SELECT 1 FROM jobs j WHERE j.id = shifts.job_id
    AND (has_org_role(j.organization_id, ARRAY['owner', 'manager', 'scheduler']::org_role[]) OR is_platform_admin())
  )
);

-- Applications
CREATE POLICY applications_select ON applications FOR SELECT USING (
  is_account_active() AND (
    professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
    OR EXISTS (
      SELECT 1 FROM shifts s JOIN jobs j ON j.id = s.job_id
      WHERE s.id = applications.shift_id AND is_org_member(j.organization_id)
    )
    OR is_platform_admin()
  )
);

CREATE POLICY applications_insert ON applications FOR INSERT WITH CHECK (
  is_account_active() AND
  professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
);

CREATE POLICY applications_update ON applications FOR UPDATE USING (
  is_account_active() AND (
    professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
    OR EXISTS (
      SELECT 1 FROM shifts s JOIN jobs j ON j.id = s.job_id
      WHERE s.id = applications.shift_id
      AND has_org_role(j.organization_id, ARRAY['owner', 'manager', 'scheduler']::org_role[])
    )
  )
);

-- Bookings
CREATE POLICY bookings_select ON bookings FOR SELECT USING (
  is_account_active() AND (
    professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
    OR is_org_member(organization_id)
    OR is_platform_admin()
    OR is_finance_admin()
  )
);

-- Bookings insert via create_booking_secure() only (security definer)
-- No direct INSERT policy for authenticated users

-- Availability
CREATE POLICY availability_rules_manage ON availability_rules FOR ALL USING (
  is_account_active() AND
  professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
);

CREATE POLICY availability_exceptions_manage ON availability_exceptions FOR ALL USING (
  is_account_active() AND
  professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
);

-- Saved searches
CREATE POLICY saved_searches_own ON saved_searches FOR ALL USING (
  is_account_active() AND user_id = auth.uid()
);

-- Messaging
CREATE POLICY conversations_select ON conversations FOR SELECT USING (
  is_account_active() AND EXISTS (
    SELECT 1 FROM conversation_members cm
    WHERE cm.conversation_id = conversations.id AND cm.user_id = auth.uid()
  )
);

CREATE POLICY conversation_members_select ON conversation_members FOR SELECT USING (
  is_account_active() AND (
    user_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM conversation_members cm2
      WHERE cm2.conversation_id = conversation_members.conversation_id
      AND cm2.user_id = auth.uid()
    )
  )
);

CREATE POLICY messages_select ON messages FOR SELECT USING (
  is_account_active() AND EXISTS (
    SELECT 1 FROM conversation_members cm
    WHERE cm.conversation_id = messages.conversation_id AND cm.user_id = auth.uid()
  )
);

CREATE POLICY messages_insert ON messages FOR INSERT WITH CHECK (
  is_account_active() AND sender_id = auth.uid() AND EXISTS (
    SELECT 1 FROM conversation_members cm
    WHERE cm.conversation_id = messages.conversation_id AND cm.user_id = auth.uid()
  )
);

-- Notifications
CREATE POLICY notifications_own ON notifications FOR ALL USING (
  is_account_active() AND user_id = auth.uid()
);

CREATE POLICY notification_prefs_own ON notification_preferences FOR ALL USING (
  is_account_active() AND user_id = auth.uid()
);

-- Subscriptions
CREATE POLICY subscriptions_select ON subscriptions FOR SELECT USING (
  is_account_active() AND (
    is_org_member(organization_id)
    OR is_platform_admin()
    OR is_finance_admin()
  )
);

CREATE POLICY subscription_plans_select ON subscription_plans FOR SELECT USING (true);

-- Stripe events (admin/finance only)
CREATE POLICY stripe_events_select ON stripe_events FOR SELECT USING (
  is_platform_admin() OR is_finance_admin()
);

-- Deletion requests
CREATE POLICY deletion_requests_own ON deletion_requests FOR SELECT USING (
  user_id = auth.uid() OR is_platform_admin()
);

CREATE POLICY deletion_requests_insert ON deletion_requests FOR INSERT WITH CHECK (
  user_id = auth.uid() AND is_account_active()
);

-- Data exports
CREATE POLICY data_exports_own ON data_exports FOR ALL USING (
  user_id = auth.uid() OR is_platform_admin()
);

-- Support cases
CREATE POLICY support_cases_own ON support_cases FOR SELECT USING (
  user_id = auth.uid() OR assigned_to = auth.uid() OR is_platform_admin()
);

CREATE POLICY support_cases_insert ON support_cases FOR INSERT WITH CHECK (
  user_id = auth.uid() AND is_account_active()
);
