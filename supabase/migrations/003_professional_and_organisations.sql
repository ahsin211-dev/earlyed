-- Migration 003: Professional Profiles and Organisations
-- EarlyEd Technologies

-- ============================================================
-- professional_profiles
-- ============================================================

CREATE TABLE public.professional_profiles (
  id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                 UUID NOT NULL UNIQUE REFERENCES public.profiles(id) ON DELETE CASCADE,
  bio                     TEXT,
  location_address        TEXT,
  location_suburb         TEXT,
  location_state          TEXT,
  location_postcode       TEXT,
  location_country        TEXT NOT NULL DEFAULT 'AU',
  latitude                DOUBLE PRECISION,
  longitude               DOUBLE PRECISION,
  travel_radius_km        INTEGER NOT NULL DEFAULT 10
                            CHECK (travel_radius_km >= 0 AND travel_radius_km <= 200),
  employment_type_pref    employment_type[],
  experience_years        SMALLINT CHECK (experience_years >= 0 AND experience_years <= 60),
  hourly_rate_min         NUMERIC(8,2) CHECK (hourly_rate_min >= 0),
  hourly_rate_max         NUMERIC(8,2) CHECK (hourly_rate_max >= 0),
  preferred_age_groups    TEXT[],    -- e.g. ['0-2', '3-5', '6-12']
  specialisations         TEXT[],    -- e.g. ['special_needs', 'montessori', 'stem']
  work_eligibility        TEXT,      -- e.g. 'citizen', 'permanent_resident', 'visa_holder'
  visa_details            TEXT,
  verification_status     verification_status NOT NULL DEFAULT 'unverified',
  verified_at             TIMESTAMPTZ,
  verified_by             UUID REFERENCES public.profiles(id),
  profile_completeness    SMALLINT NOT NULL DEFAULT 0
                            CHECK (profile_completeness >= 0 AND profile_completeness <= 100),
  is_available_for_work   BOOLEAN NOT NULL DEFAULT TRUE,
  is_public               BOOLEAN NOT NULL DEFAULT TRUE,
  created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT hourly_rate_range_valid
    CHECK (hourly_rate_max IS NULL OR hourly_rate_min IS NULL OR hourly_rate_max >= hourly_rate_min)
);

CREATE TRIGGER set_professional_profiles_updated_at
  BEFORE UPDATE ON public.professional_profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_professional_profiles_user_id ON public.professional_profiles (user_id);
CREATE INDEX idx_professional_profiles_verification ON public.professional_profiles (verification_status);
CREATE INDEX idx_professional_profiles_location ON public.professional_profiles (latitude, longitude)
  WHERE latitude IS NOT NULL AND longitude IS NOT NULL;
CREATE INDEX idx_professional_profiles_available ON public.professional_profiles (is_available_for_work)
  WHERE is_available_for_work = TRUE;

-- Full-text search index
CREATE INDEX idx_professional_profiles_fts ON public.professional_profiles
  USING gin (
    to_tsvector(
      'english',
      coalesce(bio, '') || ' ' ||
      coalesce(location_suburb, '') || ' ' ||
      coalesce(location_state, '')
    )
  );

COMMENT ON TABLE public.professional_profiles IS
  'Extended profile for childcare professionals. Private fields are never exposed via public views.';

-- ============================================================
-- professional_skills
-- ============================================================

CREATE TABLE public.professional_skills (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id UUID NOT NULL REFERENCES public.professional_profiles(id) ON DELETE CASCADE,
  skill_name      TEXT NOT NULL,
  skill_level     TEXT CHECK (skill_level IN ('beginner', 'intermediate', 'advanced', 'expert')),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT professional_skills_unique UNIQUE (professional_id, skill_name)
);

CREATE INDEX idx_professional_skills_professional ON public.professional_skills (professional_id);

-- ============================================================
-- professional_languages
-- ============================================================

CREATE TABLE public.professional_languages (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id UUID NOT NULL REFERENCES public.professional_profiles(id) ON DELETE CASCADE,
  language        TEXT NOT NULL,
  proficiency     TEXT CHECK (proficiency IN ('basic', 'conversational', 'fluent', 'native')),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT professional_languages_unique UNIQUE (professional_id, language)
);

-- ============================================================
-- professional_references
-- ============================================================

CREATE TABLE public.professional_references (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id UUID NOT NULL REFERENCES public.professional_profiles(id) ON DELETE CASCADE,
  referee_name    TEXT NOT NULL,
  organisation    TEXT,
  relationship    TEXT,
  contact_email   TEXT,
  contact_phone   TEXT,
  notes           TEXT,
  is_verified     BOOLEAN NOT NULL DEFAULT FALSE,
  verified_at     TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================
-- Public view for professional search (exposes only safe fields)
-- ============================================================

CREATE VIEW public.public_professional_profiles AS
SELECT
  pp.id,
  pp.user_id,
  p.full_name,
  p.avatar_url,
  pp.bio,
  pp.location_suburb,
  pp.location_state,
  pp.location_postcode,
  pp.location_country,
  pp.latitude,
  pp.longitude,
  pp.travel_radius_km,
  pp.employment_type_pref,
  pp.experience_years,
  pp.hourly_rate_min,
  pp.hourly_rate_max,
  pp.preferred_age_groups,
  pp.specialisations,
  pp.verification_status,
  pp.is_available_for_work,
  pp.profile_completeness,
  pp.created_at
FROM public.professional_profiles pp
JOIN public.profiles p ON p.id = pp.user_id
WHERE pp.is_public = TRUE
  AND p.account_status = 'active'
  AND p.deleted_at IS NULL
  AND p.suspended_at IS NULL;

COMMENT ON VIEW public.public_professional_profiles IS
  'Safe read-only view exposing only approved public fields for professional search. '
  'Never expose: work_eligibility details, visa_details, private contact info, or full profile.';

-- ============================================================
-- organisations
-- ============================================================

CREATE TABLE public.organisations (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  legal_name            TEXT NOT NULL,
  trading_name          TEXT,
  abn                   TEXT,
  org_type              org_type NOT NULL,
  status                org_status NOT NULL DEFAULT 'pending_verification',
  description           TEXT,
  logo_url              TEXT,
  website               TEXT,
  contact_email         TEXT,
  contact_phone         TEXT,
  billing_email         TEXT,
  stripe_customer_id    TEXT UNIQUE,
  subscription_plan     TEXT NOT NULL DEFAULT 'free',
  feature_flags         JSONB NOT NULL DEFAULT '{}',
  verified_at           TIMESTAMPTZ,
  verified_by           UUID REFERENCES public.profiles(id),
  created_by            UUID NOT NULL REFERENCES public.profiles(id),
  created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT organisations_legal_name_not_empty CHECK (legal_name <> ''),
  CONSTRAINT organisations_abn_format
    CHECK (abn IS NULL OR abn ~ '^\d{11}$')
);

CREATE TRIGGER set_organisations_updated_at
  BEFORE UPDATE ON public.organisations
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_organisations_status ON public.organisations (status);
CREATE INDEX idx_organisations_stripe_customer ON public.organisations (stripe_customer_id)
  WHERE stripe_customer_id IS NOT NULL;

-- ============================================================
-- organisation_members
-- ============================================================

CREATE TABLE public.organisation_members (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id UUID NOT NULL REFERENCES public.organisations(id) ON DELETE CASCADE,
  user_id         UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role            org_member_role NOT NULL DEFAULT 'viewer',
  status          TEXT NOT NULL DEFAULT 'active'
                    CHECK (status IN ('active', 'invited', 'suspended', 'removed')),
  invited_by      UUID REFERENCES public.profiles(id),
  invited_at      TIMESTAMPTZ,
  joined_at       TIMESTAMPTZ,
  removed_at      TIMESTAMPTZ,
  removed_by      UUID REFERENCES public.profiles(id),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT organisation_members_unique UNIQUE (organisation_id, user_id)
);

CREATE TRIGGER set_organisation_members_updated_at
  BEFORE UPDATE ON public.organisation_members
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_org_members_user ON public.organisation_members (user_id, status);
CREATE INDEX idx_org_members_org ON public.organisation_members (organisation_id, status);

-- ============================================================
-- organisation_locations
-- ============================================================

CREATE TABLE public.organisation_locations (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id UUID NOT NULL REFERENCES public.organisations(id) ON DELETE CASCADE,
  name            TEXT NOT NULL,
  address_line1   TEXT NOT NULL,
  address_line2   TEXT,
  suburb          TEXT NOT NULL,
  state           TEXT NOT NULL,
  postcode        TEXT NOT NULL,
  country         TEXT NOT NULL DEFAULT 'AU',
  latitude        DOUBLE PRECISION,
  longitude       DOUBLE PRECISION,
  phone           TEXT,
  is_primary      BOOLEAN NOT NULL DEFAULT FALSE,
  is_active       BOOLEAN NOT NULL DEFAULT TRUE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_org_locations_org ON public.organisation_locations (organisation_id);
CREATE INDEX idx_org_locations_primary ON public.organisation_locations (organisation_id, is_primary)
  WHERE is_primary = TRUE;
