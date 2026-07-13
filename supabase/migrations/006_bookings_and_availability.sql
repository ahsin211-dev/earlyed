-- Migration 006: Bookings and Availability
-- EarlyEd Technologies

-- ============================================================
-- bookings
-- ============================================================

CREATE TABLE public.bookings (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  shift_id          UUID NOT NULL REFERENCES public.shifts(id),
  professional_id   UUID NOT NULL REFERENCES public.profiles(id),
  organisation_id   UUID NOT NULL REFERENCES public.organisations(id),
  -- Denormalized shift times for the exclusion constraint
  shift_start_at    TIMESTAMPTZ NOT NULL,
  shift_end_at      TIMESTAMPTZ NOT NULL,
  status            booking_status NOT NULL DEFAULT 'confirmed',
  idempotency_key   TEXT NOT NULL UNIQUE,
  confirmed_at      TIMESTAMPTZ,
  completed_at      TIMESTAMPTZ,
  cancelled_at      TIMESTAMPTZ,
  cancelled_by      UUID REFERENCES public.profiles(id),
  cancellation_reason TEXT,
  no_show_reported_at  TIMESTAMPTZ,
  no_show_reported_by  UUID REFERENCES public.profiles(id),
  dispute_opened_at TIMESTAMPTZ,
  professional_rating  SMALLINT CHECK (professional_rating BETWEEN 1 AND 5),
  organisation_rating  SMALLINT CHECK (organisation_rating BETWEEN 1 AND 5),
  professional_notes   TEXT,
  organisation_notes   TEXT,
  metadata          JSONB NOT NULL DEFAULT '{}',
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT bookings_end_after_start CHECK (shift_end_at > shift_start_at)
);

CREATE TRIGGER set_bookings_updated_at
  BEFORE UPDATE ON public.bookings
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- CRITICAL: Exclusion constraint prevents overlapping confirmed bookings for same professional
-- Uses btree_gist extension (created in migration 001)
ALTER TABLE public.bookings
  ADD CONSTRAINT no_overlapping_confirmed_bookings
  EXCLUDE USING gist (
    professional_id WITH =,
    tstzrange(shift_start_at, shift_end_at, '[)') WITH &&
  )
  WHERE (status IN ('confirmed', 'pending_completion'));

CREATE INDEX idx_bookings_professional ON public.bookings (professional_id, status);
CREATE INDEX idx_bookings_organisation ON public.bookings (organisation_id, status);
CREATE INDEX idx_bookings_shift ON public.bookings (shift_id);
CREATE INDEX idx_bookings_dates ON public.bookings (shift_start_at, shift_end_at);

COMMENT ON TABLE public.bookings IS
  'Confirmed bookings. Never insert directly — use book_shift_atomic() stored procedure.';
COMMENT ON CONSTRAINT no_overlapping_confirmed_bookings ON public.bookings IS
  'Prevents a professional from having two overlapping confirmed bookings. '
  'This constraint is the final safety net after application-level checks.';

-- ============================================================
-- book_shift_atomic stored procedure
-- ============================================================

CREATE OR REPLACE FUNCTION public.book_shift_atomic(
  p_shift_id        UUID,
  p_professional_id UUID,
  p_idempotency_key TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_shift           RECORD;
  v_booking_id      UUID;
  v_conflict_count  INTEGER;
  v_credential_ok   BOOLEAN;
  v_org_id          UUID;
BEGIN
  -- Idempotency: return existing booking if this key was already processed
  SELECT id INTO v_booking_id
  FROM public.bookings
  WHERE idempotency_key = p_idempotency_key;

  IF FOUND THEN
    RETURN jsonb_build_object(
      'success', true,
      'booking_id', v_booking_id,
      'idempotent', true
    );
  END IF;

  -- Lock the shift row (NOWAIT raises exception immediately if locked)
  SELECT s.*, j.organisation_id INTO v_shift
  FROM public.shifts s
  JOIN public.jobs j ON j.id = s.job_id
  WHERE s.id = p_shift_id
  FOR UPDATE NOWAIT;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error', 'SHIFT_NOT_FOUND');
  END IF;

  v_org_id := v_shift.organisation_id;

  IF v_shift.status NOT IN ('open', 'filling') THEN
    RETURN jsonb_build_object(
      'success', false, 'error', 'SHIFT_NOT_AVAILABLE',
      'detail', v_shift.status::TEXT
    );
  END IF;

  IF v_shift.filled_count >= v_shift.workers_required THEN
    RETURN jsonb_build_object('success', false, 'error', 'SHIFT_FULL');
  END IF;

  -- Check professional account is active
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = p_professional_id
      AND suspended_at IS NULL
      AND deleted_at IS NULL
      AND account_status = 'active'
  ) THEN
    RETURN jsonb_build_object('success', false, 'error', 'PROFESSIONAL_NOT_ACTIVE');
  END IF;

  -- Check professional verification requirement
  IF v_shift.requires_verified_professional THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.professional_profiles
      WHERE user_id = p_professional_id
        AND verification_status = 'verified'
    ) THEN
      RETURN jsonb_build_object('success', false, 'error', 'PROFESSIONAL_NOT_VERIFIED');
    END IF;
  END IF;

  -- Explicit conflict check (belt-and-suspenders before exclusion constraint)
  SELECT COUNT(*) INTO v_conflict_count
  FROM public.bookings b
  WHERE b.professional_id = p_professional_id
    AND b.status IN ('confirmed', 'pending_completion')
    AND tstzrange(b.shift_start_at, b.shift_end_at, '[)') &&
        tstzrange(v_shift.start_at, v_shift.end_at, '[)');

  IF v_conflict_count > 0 THEN
    RETURN jsonb_build_object(
      'success', false, 'error', 'BOOKING_CONFLICT',
      'detail', 'Professional has an overlapping confirmed booking'
    );
  END IF;

  -- Check mandatory credentials are approved and not expired
  SELECT NOT EXISTS (
    SELECT 1
    FROM public.job_requirements jr
    WHERE jr.job_id = v_shift.job_id
      AND jr.is_mandatory = TRUE
      AND jr.requirement_type = 'credential'
      AND NOT EXISTS (
        SELECT 1 FROM public.credentials c
        WHERE c.professional_id = p_professional_id
          AND c.credential_type_id = jr.credential_type_id
          AND c.status = 'approved'
          AND (c.expiry_date IS NULL OR c.expiry_date > CURRENT_DATE)
      )
  ) INTO v_credential_ok;

  IF NOT v_credential_ok THEN
    RETURN jsonb_build_object('success', false, 'error', 'MISSING_REQUIRED_CREDENTIALS');
  END IF;

  -- Insert booking
  INSERT INTO public.bookings (
    shift_id,
    professional_id,
    organisation_id,
    shift_start_at,
    shift_end_at,
    status,
    idempotency_key,
    confirmed_at
  ) VALUES (
    p_shift_id,
    p_professional_id,
    v_org_id,
    v_shift.start_at,
    v_shift.end_at,
    'confirmed',
    p_idempotency_key,
    NOW()
  )
  RETURNING id INTO v_booking_id;

  -- Update shift filled_count and status
  UPDATE public.shifts
  SET
    filled_count = filled_count + 1,
    status = CASE
      WHEN filled_count + 1 >= workers_required THEN 'filled'::shift_status
      ELSE 'filling'::shift_status
    END,
    updated_at = NOW()
  WHERE id = p_shift_id;

  -- Audit log
  INSERT INTO public.audit_logs (actor_id, action, resource_type, resource_id, metadata)
  VALUES (
    p_professional_id,
    'booking_created',
    'booking',
    v_booking_id,
    jsonb_build_object(
      'shift_id', p_shift_id,
      'organisation_id', v_org_id,
      'professional_id', p_professional_id,
      'idempotency_key', p_idempotency_key,
      'shift_start_at', v_shift.start_at,
      'shift_end_at', v_shift.end_at
    )
  );

  RETURN jsonb_build_object(
    'success', true,
    'booking_id', v_booking_id,
    'idempotent', false
  );

EXCEPTION
  WHEN lock_not_available THEN
    RETURN jsonb_build_object(
      'success', false, 'error', 'CONCURRENT_BOOKING_ATTEMPT',
      'detail', 'Another booking is being processed for this shift. Please retry.'
    );
  WHEN exclusion_violation THEN
    RETURN jsonb_build_object(
      'success', false, 'error', 'BOOKING_CONFLICT',
      'detail', 'Exclusion constraint prevented overlapping booking'
    );
END;
$$;

COMMENT ON FUNCTION public.book_shift_atomic IS
  'Atomically books a shift for a professional. Handles idempotency, conflict detection, '
  'credential checks, and audit logging. Called from the book-shift Edge Function only.';

-- ============================================================
-- availability_rules (recurring weekly availability)
-- ============================================================

CREATE TABLE public.availability_rules (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  day_of_week     SMALLINT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),  -- 0=Sunday
  start_time      TIME NOT NULL,
  end_time        TIME NOT NULL,
  effective_from  DATE NOT NULL DEFAULT CURRENT_DATE,
  effective_until DATE,
  timezone        TEXT NOT NULL DEFAULT 'Australia/Sydney',
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT availability_end_after_start CHECK (end_time > start_time),
  CONSTRAINT availability_effective_valid
    CHECK (effective_until IS NULL OR effective_until > effective_from)
);

CREATE TRIGGER set_availability_rules_updated_at
  BEFORE UPDATE ON public.availability_rules
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_availability_rules_professional ON public.availability_rules (professional_id);
CREATE INDEX idx_availability_rules_day ON public.availability_rules (professional_id, day_of_week);

-- ============================================================
-- availability_exceptions (specific date overrides)
-- ============================================================

CREATE TABLE public.availability_exceptions (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  exception_date  DATE NOT NULL,
  is_available    BOOLEAN NOT NULL DEFAULT FALSE,
  start_time      TIME,   -- if is_available = true, specific available hours
  end_time        TIME,
  reason          TEXT,
  timezone        TEXT NOT NULL DEFAULT 'Australia/Sydney',
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT availability_exceptions_unique UNIQUE (professional_id, exception_date),
  CONSTRAINT availability_exception_times_valid
    CHECK (
      (is_available = FALSE) OR
      (is_available = TRUE AND start_time IS NOT NULL AND end_time IS NOT NULL AND end_time > start_time)
    )
);

CREATE INDEX idx_availability_exceptions_professional ON public.availability_exceptions (professional_id);
CREATE INDEX idx_availability_exceptions_date ON public.availability_exceptions (professional_id, exception_date);
