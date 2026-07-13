-- Migration 005: Jobs, Shifts, and Job Requirements
-- EarlyEd Technologies

-- ============================================================
-- jobs
-- ============================================================

CREATE TABLE public.jobs (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organisation_id       UUID NOT NULL REFERENCES public.organisations(id) ON DELETE CASCADE,
  location_id           UUID REFERENCES public.organisation_locations(id),
  created_by            UUID NOT NULL REFERENCES public.profiles(id),
  title                 TEXT NOT NULL,
  role_type             TEXT NOT NULL,   -- e.g. 'early_childhood_educator', 'room_leader'
  job_type              job_type NOT NULL,
  description           TEXT NOT NULL,
  status                job_status NOT NULL DEFAULT 'draft',
  pay_rate_min          NUMERIC(8,2) CHECK (pay_rate_min >= 0),
  pay_rate_max          NUMERIC(8,2) CHECK (pay_rate_max >= 0),
  pay_rate_type         TEXT CHECK (pay_rate_type IN ('hourly', 'daily', 'annual', 'negotiable')),
  application_deadline  TIMESTAMPTZ,
  is_remote             BOOLEAN NOT NULL DEFAULT FALSE,
  address_override      TEXT,           -- if different from org location
  suburb_override       TEXT,
  state_override        TEXT,
  postcode_override     TEXT,
  latitude_override     DOUBLE PRECISION,
  longitude_override    DOUBLE PRECISION,
  published_at          TIMESTAMPTZ,
  filled_at             TIMESTAMPTZ,
  completed_at          TIMESTAMPTZ,
  cancelled_at          TIMESTAMPTZ,
  archived_at           TIMESTAMPTZ,
  metadata              JSONB NOT NULL DEFAULT '{}',
  created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT jobs_title_not_empty CHECK (title <> ''),
  CONSTRAINT jobs_description_not_empty CHECK (description <> ''),
  CONSTRAINT jobs_pay_range_valid
    CHECK (pay_rate_max IS NULL OR pay_rate_min IS NULL OR pay_rate_max >= pay_rate_min)
);

CREATE TRIGGER set_jobs_updated_at
  BEFORE UPDATE ON public.jobs
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_jobs_organisation ON public.jobs (organisation_id);
CREATE INDEX idx_jobs_status ON public.jobs (status, created_at DESC);
CREATE INDEX idx_jobs_type_status ON public.jobs (job_type, status);
CREATE INDEX idx_jobs_published ON public.jobs (published_at DESC)
  WHERE status = 'published';

-- Full-text search
CREATE INDEX idx_jobs_fts ON public.jobs
  USING gin (
    to_tsvector('english', coalesce(title, '') || ' ' || coalesce(description, '') || ' ' || coalesce(role_type, ''))
  );

COMMENT ON TABLE public.jobs IS
  'Job and shift postings created by organisations. Status transitions are enforced by the application layer.';

-- ============================================================
-- shifts (child of jobs)
-- ============================================================

CREATE TABLE public.shifts (
  id                              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id                          UUID NOT NULL REFERENCES public.jobs(id) ON DELETE CASCADE,
  start_at                        TIMESTAMPTZ NOT NULL,
  end_at                          TIMESTAMPTZ NOT NULL,
  workers_required                SMALLINT NOT NULL DEFAULT 1 CHECK (workers_required >= 1),
  filled_count                    SMALLINT NOT NULL DEFAULT 0 CHECK (filled_count >= 0),
  pay_rate                        NUMERIC(8,2) CHECK (pay_rate >= 0),
  status                          shift_status NOT NULL DEFAULT 'open',
  requires_verified_professional  BOOLEAN NOT NULL DEFAULT TRUE,
  is_recurring                    BOOLEAN NOT NULL DEFAULT FALSE,
  recurrence_rule                 TEXT,  -- iCal RRULE string for recurring shifts
  parent_shift_id                 UUID REFERENCES public.shifts(id),  -- for recurrence
  notes                           TEXT,
  created_at                      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at                      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT shifts_end_after_start CHECK (end_at > start_at),
  CONSTRAINT shifts_filled_not_exceed_required CHECK (filled_count <= workers_required)
);

CREATE TRIGGER set_shifts_updated_at
  BEFORE UPDATE ON public.shifts
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_shifts_job ON public.shifts (job_id);
CREATE INDEX idx_shifts_status ON public.shifts (status);
CREATE INDEX idx_shifts_start_at ON public.shifts (start_at, status);
CREATE INDEX idx_shifts_open ON public.shifts (start_at)
  WHERE status IN ('open', 'filling');

-- ============================================================
-- job_requirements
-- ============================================================

CREATE TABLE public.job_requirements (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id              UUID NOT NULL REFERENCES public.jobs(id) ON DELETE CASCADE,
  requirement_type    requirement_type NOT NULL,
  credential_type_id  UUID REFERENCES public.credential_types(id),
  skill_name          TEXT,
  experience_years    SMALLINT,
  description         TEXT,
  is_mandatory        BOOLEAN NOT NULL DEFAULT TRUE,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT job_requirements_has_target
    CHECK (
      (requirement_type = 'credential' AND credential_type_id IS NOT NULL) OR
      (requirement_type = 'skill' AND skill_name IS NOT NULL) OR
      (requirement_type IN ('experience', 'qualification'))
    )
);

CREATE INDEX idx_job_requirements_job ON public.job_requirements (job_id);

-- ============================================================
-- applications
-- ============================================================

CREATE TABLE public.applications (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id          UUID NOT NULL REFERENCES public.jobs(id) ON DELETE CASCADE,
  shift_id        UUID REFERENCES public.shifts(id) ON DELETE CASCADE,
  professional_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status          application_status NOT NULL DEFAULT 'pending',
  cover_note      TEXT,
  applied_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  reviewed_at     TIMESTAMPTZ,
  reviewed_by     UUID REFERENCES public.profiles(id),
  review_note     TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  -- Prevent duplicate active applications
  CONSTRAINT no_duplicate_active_applications
    UNIQUE (job_id, shift_id, professional_id)
);

CREATE TRIGGER set_applications_updated_at
  BEFORE UPDATE ON public.applications
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_applications_professional ON public.applications (professional_id, status);
CREATE INDEX idx_applications_job ON public.applications (job_id, status);
CREATE INDEX idx_applications_shift ON public.applications (shift_id, status)
  WHERE shift_id IS NOT NULL;

-- ============================================================
-- invitations (org invites professional to a job/shift)
-- ============================================================

CREATE TABLE public.invitations (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id          UUID NOT NULL REFERENCES public.jobs(id) ON DELETE CASCADE,
  shift_id        UUID REFERENCES public.shifts(id) ON DELETE CASCADE,
  professional_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  sent_by         UUID NOT NULL REFERENCES public.profiles(id),
  status          invitation_status NOT NULL DEFAULT 'pending',
  message         TEXT,
  expires_at      TIMESTAMPTZ,
  responded_at    TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT invitations_unique_active
    UNIQUE (job_id, shift_id, professional_id)
);

CREATE TRIGGER set_invitations_updated_at
  BEFORE UPDATE ON public.invitations
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_invitations_professional ON public.invitations (professional_id, status);
CREATE INDEX idx_invitations_job ON public.invitations (job_id);
