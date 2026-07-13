-- RLS Foundation: Helper Functions and Base Policies
-- Migration: 20260713000004

-- =============================================================================
-- AUTH EXT HELPERS
-- =============================================================================

CREATE OR REPLACE FUNCTION auth_ext.is_active_user()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND account_status = 'active'
      AND deleted_at IS NULL
  );
$$;

CREATE OR REPLACE FUNCTION auth_ext.has_platform_role(p_role public.platform_role_enum)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = auth.uid() AND role = p_role
  ) AND auth_ext.is_active_user();
$$;

CREATE OR REPLACE FUNCTION auth_ext.has_platform_capability(p_capability TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles ur
    WHERE ur.user_id = auth.uid()
      AND ur.capabilities ? p_capability
  ) AND auth_ext.is_active_user();
$$;

CREATE OR REPLACE FUNCTION auth_ext.is_org_member(p_org_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.organization_members om
    WHERE om.organization_id = p_org_id
      AND om.user_id = auth.uid()
      AND om.status = 'active'
  ) AND auth_ext.is_active_user();
$$;

CREATE OR REPLACE FUNCTION auth_ext.org_member_role(p_org_id UUID)
RETURNS public.org_member_role_enum
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT om.role FROM public.organization_members om
  WHERE om.organization_id = p_org_id
    AND om.user_id = auth.uid()
    AND om.status = 'active'
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION auth_ext.can_manage_org(p_org_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT auth_ext.org_member_role(p_org_id) IN ('owner', 'manager');
$$;

CREATE OR REPLACE FUNCTION auth_ext.can_schedule_org(p_org_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT auth_ext.org_member_role(p_org_id) IN ('owner', 'manager', 'recruiter');
$$;

CREATE OR REPLACE FUNCTION auth_ext.is_conversation_member(p_conversation_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.conversation_members cm
    WHERE cm.conversation_id = p_conversation_id
      AND cm.user_id = auth.uid()
  ) AND auth_ext.is_active_user();
$$;

CREATE OR REPLACE FUNCTION auth_ext.org_has_feature(p_org_id UUID, p_feature_code TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(
    (
      SELECT pf.enabled
      FROM public.subscriptions s
      JOIN public.plan_features pf ON pf.plan_code = s.plan_code
      WHERE s.organization_id = p_org_id
        AND s.status IN ('trialing', 'active')
        AND pf.feature_code = p_feature_code
    ),
    FALSE
  );
$$;

-- =============================================================================
-- PROFILES RLS
-- =============================================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY profiles_select_self ON public.profiles
  FOR SELECT TO authenticated
  USING (id = auth.uid() OR auth_ext.has_platform_capability('user_management'));

CREATE POLICY profiles_update_self ON public.profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid() AND auth_ext.is_active_user())
  WITH CHECK (id = auth.uid());

-- =============================================================================
-- PROFESSIONAL PROFILES RLS
-- =============================================================================

ALTER TABLE public.professional_profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY professional_profiles_owner ON public.professional_profiles
  FOR ALL TO authenticated
  USING (user_id = auth.uid() AND auth_ext.is_active_user())
  WITH CHECK (user_id = auth.uid());

CREATE POLICY professional_profiles_public_read ON public.professional_profiles
  FOR SELECT TO authenticated
  USING (
    auth_ext.is_active_user()
    AND (visibility_settings->>'public_profile')::BOOLEAN = TRUE
    AND verification_status IN ('approved', 'partial')
  );

-- =============================================================================
-- ORGANIZATIONS RLS
-- =============================================================================

ALTER TABLE public.organizations ENABLE ROW LEVEL SECURITY;

CREATE POLICY organizations_member_read ON public.organizations
  FOR SELECT TO authenticated
  USING (auth_ext.is_org_member(id) OR auth_ext.has_platform_capability('org_management'));

CREATE POLICY organizations_owner_write ON public.organizations
  FOR UPDATE TO authenticated
  USING (auth_ext.can_manage_org(id))
  WITH CHECK (auth_ext.can_manage_org(id));

-- =============================================================================
-- ORGANIZATION MEMBERS RLS
-- =============================================================================

ALTER TABLE public.organization_members ENABLE ROW LEVEL SECURITY;

CREATE POLICY org_members_read ON public.organization_members
  FOR SELECT TO authenticated
  USING (auth_ext.is_org_member(organization_id) OR user_id = auth.uid());

CREATE POLICY org_members_manage ON public.organization_members
  FOR ALL TO authenticated
  USING (auth_ext.can_manage_org(organization_id))
  WITH CHECK (auth_ext.can_manage_org(organization_id));

-- =============================================================================
-- BOOKINGS RLS
-- =============================================================================

ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;

CREATE POLICY bookings_party_read ON public.bookings
  FOR SELECT TO authenticated
  USING (
    auth_ext.is_org_member(organization_id)
    OR EXISTS (
      SELECT 1 FROM public.professional_profiles pp
      WHERE pp.id = professional_id AND pp.user_id = auth.uid()
    )
    OR auth_ext.has_platform_capability('marketplace_moderation')
  );

-- Writes via confirm_booking RPC / Edge Functions primarily
CREATE POLICY bookings_org_insert ON public.bookings
  FOR INSERT TO authenticated
  WITH CHECK (auth_ext.can_schedule_org(organization_id));

-- =============================================================================
-- AUDIT LOGS RLS (read-only for admins)
-- =============================================================================

ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY audit_logs_admin_read ON public.audit_logs
  FOR SELECT TO authenticated
  USING (auth_ext.has_platform_capability('audit_access'));

-- No INSERT/UPDATE/DELETE policies for authenticated - service role + triggers only

-- =============================================================================
-- STRIPE EVENTS (no client access)
-- =============================================================================

ALTER TABLE public.stripe_events ENABLE ROW LEVEL SECURITY;
-- No policies = deny all for authenticated/anon; service role bypasses RLS

-- =============================================================================
-- SUBSCRIPTIONS RLS
-- =============================================================================

ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;

CREATE POLICY subscriptions_org_owner ON public.subscriptions
  FOR SELECT TO authenticated
  USING (
    auth_ext.org_member_role(organization_id) = 'owner'
    OR auth_ext.has_platform_capability('billing_oversight')
  );

-- =============================================================================
-- PUBLIC PROFILE VIEW
-- =============================================================================

CREATE OR REPLACE VIEW public.professional_public_profiles AS
SELECT
  pp.id,
  pp.user_id,
  p.first_name,
  p.last_name,
  p.avatar_url,
  pp.biography,
  pp.skills,
  pp.years_experience,
  pp.preferred_age_groups,
  pp.specializations,
  pp.languages,
  pp.hourly_rate_min,
  pp.hourly_rate_max,
  pp.verification_status,
  pp.profile_completeness
FROM public.professional_profiles pp
JOIN public.profiles p ON p.id = pp.user_id
WHERE (pp.visibility_settings->>'public_profile')::BOOLEAN = TRUE
  AND pp.verification_status IN ('approved', 'partial')
  AND p.account_status = 'active'
  AND p.deleted_at IS NULL;

COMMENT ON VIEW public.professional_public_profiles IS
  'Approved public fields only - used for org search results';
