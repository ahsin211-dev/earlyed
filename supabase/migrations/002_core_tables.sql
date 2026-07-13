-- Migration 002: Core Tables — Profiles, Roles, Auth Helpers
-- EarlyEd Technologies

-- ============================================================
-- profiles (extends auth.users 1:1)
-- ============================================================

CREATE TABLE public.profiles (
  id                  UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email               TEXT NOT NULL,
  full_name           TEXT,
  avatar_url          TEXT,
  phone               TEXT,
  account_status      account_status NOT NULL DEFAULT 'active',
  suspended_at        TIMESTAMPTZ,
  suspended_by        UUID REFERENCES auth.users(id),
  suspension_reason   TEXT,
  deactivated_at      TIMESTAMPTZ,
  deleted_at          TIMESTAMPTZ,
  terms_accepted_at   TIMESTAMPTZ,
  privacy_accepted_at TIMESTAMPTZ,
  marketing_consent   BOOLEAN NOT NULL DEFAULT FALSE,
  timezone            TEXT NOT NULL DEFAULT 'Australia/Sydney',
  locale              TEXT NOT NULL DEFAULT 'en-AU',
  created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT profiles_email_not_empty CHECK (email <> ''),
  CONSTRAINT profiles_suspended_at_requires_reason
    CHECK (suspended_at IS NULL OR suspension_reason IS NOT NULL)
);

CREATE TRIGGER set_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_profiles_account_status ON public.profiles (account_status);
CREATE INDEX idx_profiles_email ON public.profiles (lower(email));

COMMENT ON TABLE public.profiles IS
  'One-to-one extension of auth.users. Contains account lifecycle state and consent records.';

-- ============================================================
-- user_roles
-- ============================================================

CREATE TABLE public.user_roles (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role        user_role_enum NOT NULL,
  granted_by  UUID REFERENCES public.profiles(id),
  granted_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expires_at  TIMESTAMPTZ,
  revoked_at  TIMESTAMPTZ,
  revoked_by  UUID REFERENCES public.profiles(id),
  notes       TEXT,

  CONSTRAINT user_roles_unique_active UNIQUE (user_id, role)
    DEFERRABLE INITIALLY DEFERRED
);

CREATE INDEX idx_user_roles_user_id ON public.user_roles (user_id);
CREATE INDEX idx_user_roles_role ON public.user_roles (role);

COMMENT ON TABLE public.user_roles IS
  'Application roles assigned to users. Do not rely on auth.users metadata for role checks.';

-- ============================================================
-- Auth Helper Functions
-- Used in RLS policies. SECURITY DEFINER prevents table enumeration by callers.
-- ============================================================

CREATE OR REPLACE FUNCTION auth.has_role(role_name TEXT)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles
    WHERE user_id = auth.uid()
      AND role = role_name::user_role_enum
      AND revoked_at IS NULL
      AND (expires_at IS NULL OR expires_at > NOW())
  );
$$;

CREATE OR REPLACE FUNCTION auth.is_org_member(
  org_id UUID,
  min_role org_member_role DEFAULT 'viewer'
)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.organisation_members
    WHERE user_id = auth.uid()
      AND organisation_id = org_id
      AND status = 'active'
      AND CASE min_role
            WHEN 'owner'    THEN role = 'owner'
            WHEN 'manager'  THEN role IN ('owner', 'manager')
            WHEN 'recruiter'THEN role IN ('owner', 'manager', 'recruiter')
            ELSE                 role IN ('owner', 'manager', 'recruiter', 'viewer')
          END
  );
$$;

CREATE OR REPLACE FUNCTION auth.is_account_active()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND suspended_at IS NULL
      AND deleted_at IS NULL
      AND account_status = 'active'
  );
$$;

CREATE OR REPLACE FUNCTION auth.my_organisations()
RETURNS SETOF UUID
LANGUAGE sql
SECURITY DEFINER
STABLE
AS $$
  SELECT organisation_id
  FROM public.organisation_members
  WHERE user_id = auth.uid()
    AND status = 'active';
$$;

-- ============================================================
-- Function: sync profile on auth.users creation
-- Called by Supabase Auth trigger (configured in dashboard)
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, avatar_url)
  VALUES (
    NEW.id,
    NEW.email,
    NEW.raw_user_meta_data->>'full_name',
    NEW.raw_user_meta_data->>'avatar_url'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

-- This trigger is registered in the Supabase dashboard under Authentication > Hooks,
-- or via: CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users ...
-- Note: Supabase manages auth.users triggers; use the Dashboard to register this function.

-- ============================================================
-- Function: Custom JWT claims hook
-- Injects application roles into the JWT access token.
-- Register in Supabase Dashboard: Authentication > Hooks > Custom Access Token
-- ============================================================

CREATE OR REPLACE FUNCTION public.custom_access_token_hook(event JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  claims     JSONB;
  user_roles TEXT[];
BEGIN
  claims := event->'claims';

  SELECT ARRAY_AGG(role::TEXT)
  INTO user_roles
  FROM public.user_roles
  WHERE user_id = (event->>'user_id')::UUID
    AND revoked_at IS NULL
    AND (expires_at IS NULL OR expires_at > NOW());

  claims := jsonb_set(
    claims,
    '{app_metadata,roles}',
    COALESCE(to_jsonb(user_roles), '[]'::jsonb)
  );

  RETURN jsonb_set(event, '{claims}', claims);
END;
$$;

GRANT EXECUTE ON FUNCTION public.custom_access_token_hook TO supabase_auth_admin;
REVOKE EXECUTE ON FUNCTION public.custom_access_token_hook FROM PUBLIC;
