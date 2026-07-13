-- EarlyEd Platform: Marketplace, Availability, Bookings
-- Migration: 00003

CREATE TABLE jobs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  location_id uuid REFERENCES organization_locations(id),
  title text NOT NULL,
  description text,
  job_type job_type NOT NULL DEFAULT 'shift',
  role_type text,
  status job_status NOT NULL DEFAULT 'draft',
  visibility text NOT NULL DEFAULT 'public' CHECK (visibility IN ('public', 'private', 'invited_only')),
  pay_rate_min numeric(10,2),
  pay_rate_max numeric(10,2),
  application_deadline timestamptz,
  published_at timestamptz,
  created_by uuid REFERENCES profiles(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER jobs_updated_at
  BEFORE UPDATE ON jobs FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE INDEX idx_jobs_org ON jobs(organization_id, status);
CREATE INDEX idx_jobs_published ON jobs(status, published_at) WHERE status = 'published';

CREATE TABLE shifts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id uuid NOT NULL REFERENCES jobs(id) ON DELETE CASCADE,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  slots_total integer NOT NULL DEFAULT 1 CHECK (slots_total > 0),
  slots_filled integer NOT NULL DEFAULT 0 CHECK (slots_filled >= 0),
  pay_rate numeric(10,2),
  status shift_status NOT NULL DEFAULT 'open',
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT chk_shift_times CHECK (ends_at > starts_at),
  CONSTRAINT chk_slots_valid CHECK (slots_filled <= slots_total)
);

CREATE TRIGGER shifts_updated_at
  BEFORE UPDATE ON shifts FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE INDEX idx_shifts_job ON shifts(job_id);
CREATE INDEX idx_shifts_time ON shifts(starts_at, status);

CREATE TABLE job_requirements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id uuid NOT NULL REFERENCES jobs(id) ON DELETE CASCADE,
  requirement_type text NOT NULL CHECK (requirement_type IN ('credential', 'skill')),
  requirement_id uuid NOT NULL,
  is_mandatory boolean NOT NULL DEFAULT true,
  UNIQUE (job_id, requirement_type, requirement_id)
);

CREATE TABLE applications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  shift_id uuid NOT NULL REFERENCES shifts(id) ON DELETE CASCADE,
  professional_id uuid NOT NULL REFERENCES professional_profiles(id) ON DELETE CASCADE,
  status application_status NOT NULL DEFAULT 'pending',
  cover_note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (shift_id, professional_id)
);

CREATE INDEX idx_applications_shift ON applications(shift_id, status);
CREATE INDEX idx_applications_professional ON applications(professional_id);

CREATE TABLE invitations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  shift_id uuid NOT NULL REFERENCES shifts(id) ON DELETE CASCADE,
  professional_id uuid NOT NULL REFERENCES professional_profiles(id) ON DELETE CASCADE,
  invited_by uuid NOT NULL REFERENCES profiles(id),
  status invitation_status NOT NULL DEFAULT 'pending',
  message text,
  expires_at timestamptz NOT NULL DEFAULT (now() + interval '7 days'),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (shift_id, professional_id)
);

CREATE TABLE bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  shift_id uuid NOT NULL REFERENCES shifts(id),
  professional_id uuid NOT NULL REFERENCES professional_profiles(id),
  organization_id uuid NOT NULL REFERENCES organizations(id),
  application_id uuid REFERENCES applications(id),
  status booking_status NOT NULL DEFAULT 'confirmed',
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  shift_time tstzrange GENERATED ALWAYS AS (tstzrange(starts_at, ends_at, '[)')) STORED,
  pay_rate numeric(10,2),
  idempotency_key text UNIQUE,
  confirmed_by uuid REFERENCES profiles(id),
  cancelled_at timestamptz,
  cancellation_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT chk_booking_times CHECK (ends_at > starts_at),
  CONSTRAINT uq_booking_shift_professional UNIQUE (shift_id, professional_id)
);

CREATE TRIGGER bookings_updated_at
  BEFORE UPDATE ON bookings FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Prevent overlapping confirmed bookings for same professional
ALTER TABLE bookings
  ADD CONSTRAINT excl_booking_no_overlap
  EXCLUDE USING gist (
    professional_id WITH =,
    shift_time WITH &&
  )
  WHERE (status = 'confirmed');

CREATE INDEX idx_bookings_professional ON bookings(professional_id, status);
CREATE INDEX idx_bookings_org ON bookings(organization_id, status);

-- Availability
CREATE TABLE availability_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id uuid NOT NULL REFERENCES professional_profiles(id) ON DELETE CASCADE,
  day_of_week integer NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
  start_time time NOT NULL,
  end_time time NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT chk_availability_time CHECK (end_time > start_time)
);

CREATE TABLE availability_exceptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id uuid NOT NULL REFERENCES professional_profiles(id) ON DELETE CASCADE,
  exception_date date NOT NULL,
  is_available boolean NOT NULL DEFAULT false,
  start_time time,
  end_time time,
  reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (professional_id, exception_date)
);

CREATE TABLE saved_searches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  search_type text NOT NULL CHECK (search_type IN ('professionals', 'opportunities')),
  name text NOT NULL,
  filters jsonb NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Availability check function
CREATE OR REPLACE FUNCTION is_professional_available(
  p_professional_id uuid,
  p_starts_at timestamptz,
  p_ends_at timestamptz
)
RETURNS boolean AS $$
DECLARE
  v_date date;
  v_dow integer;
  v_start_time time;
  v_end_time time;
BEGIN
  v_date := (p_starts_at AT TIME ZONE 'UTC')::date;
  v_dow := EXTRACT(DOW FROM p_starts_at)::integer;
  v_start_time := (p_starts_at AT TIME ZONE 'UTC')::time;
  v_end_time := (p_ends_at AT TIME ZONE 'UTC')::time;

  -- Check blocking exceptions
  IF EXISTS (
    SELECT 1 FROM availability_exceptions ae
    WHERE ae.professional_id = p_professional_id
    AND ae.exception_date = v_date
    AND (
      ae.is_available = false
      OR (ae.start_time IS NOT NULL AND ae.end_time IS NOT NULL
          AND tstzrange(p_starts_at, p_ends_at, '[)') && tstzrange(
            (v_date + ae.start_time) AT TIME ZONE 'UTC',
            (v_date + ae.end_time) AT TIME ZONE 'UTC', '[)'))
    )
  ) THEN
  -- Unavailable exception that blocks the window
    IF EXISTS (
      SELECT 1 FROM availability_exceptions ae
      WHERE ae.professional_id = p_professional_id
      AND ae.exception_date = v_date AND ae.is_available = false
    ) THEN
      RETURN false;
    END IF;
  END IF;

  -- Check recurring rules (at least one rule must cover the window)
  IF NOT EXISTS (
    SELECT 1 FROM availability_rules ar
    WHERE ar.professional_id = p_professional_id
    AND ar.is_active = true
    AND ar.day_of_week = v_dow
    AND ar.start_time <= v_start_time
    AND ar.end_time >= v_end_time
  ) THEN
    -- Allow if positive exception exists for this date
    IF NOT EXISTS (
      SELECT 1 FROM availability_exceptions ae
      WHERE ae.professional_id = p_professional_id
      AND ae.exception_date = v_date AND ae.is_available = true
    ) THEN
      RETURN false;
    END IF;
  END IF;

  RETURN true;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public;

-- Check required credentials for a job
CREATE OR REPLACE FUNCTION professional_meets_job_requirements(
  p_professional_id uuid,
  p_job_id uuid
)
RETURNS boolean AS $$
BEGIN
  RETURN NOT EXISTS (
    SELECT 1 FROM job_requirements jr
    WHERE jr.job_id = p_job_id
    AND jr.is_mandatory = true
    AND jr.requirement_type = 'credential'
    AND NOT EXISTS (
      SELECT 1 FROM credentials c
      WHERE c.professional_id = p_professional_id
      AND c.type_id = jr.requirement_id
      AND c.status = 'approved'
      AND (c.expiry_date IS NULL OR c.expiry_date >= CURRENT_DATE)
    )
  );
END;
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;
