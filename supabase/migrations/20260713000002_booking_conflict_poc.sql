-- Booking Conflict Proof of Concept
-- Migration: 20260713000002

-- Prevent overlapping confirmed/pending bookings for same professional
ALTER TABLE public.bookings
  ADD CONSTRAINT bookings_no_professional_overlap
  EXCLUDE USING gist (
    professional_id WITH =,
    tstzrange(starts_at, ends_at, '[)') WITH &&
  )
  WHERE (status IN ('pending', 'confirmed'));

-- Prevent duplicate booking for same shift + professional
ALTER TABLE public.bookings
  ADD CONSTRAINT bookings_unique_shift_professional
  UNIQUE (shift_id, professional_id);

-- =============================================================================
-- confirm_booking RPC (SECURITY DEFINER)
-- =============================================================================

CREATE OR REPLACE FUNCTION public.confirm_booking(
  p_shift_id UUID,
  p_professional_id UUID,
  p_organization_id UUID,
  p_idempotency_key TEXT,
  p_application_id UUID DEFAULT NULL
)
RETURNS public.bookings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_shift public.shifts;
  v_job public.jobs;
  v_account_status public.account_status_enum;
  v_verification_status public.verification_status_enum;
  v_confirmed_count INT;
  v_existing public.bookings;
  v_booking public.bookings;
BEGIN
  -- Idempotency: return existing booking if key already used
  SELECT * INTO v_existing FROM public.bookings WHERE idempotency_key = p_idempotency_key;
  IF FOUND THEN
    RETURN v_existing;
  END IF;

  -- Lock shift row to prevent capacity race
  SELECT s.* INTO v_shift
  FROM public.shifts s
  WHERE s.id = p_shift_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'SHIFT_NOT_FOUND' USING ERRCODE = 'P0001';
  END IF;

  IF v_shift.status NOT IN ('published') THEN
    RAISE EXCEPTION 'SHIFT_NOT_PUBLISHED' USING ERRCODE = 'P0001';
  END IF;

  SELECT j.* INTO v_job FROM public.jobs j WHERE j.id = v_shift.job_id;

  IF v_job.organization_id != p_organization_id THEN
    RAISE EXCEPTION 'ORG_MISMATCH' USING ERRCODE = 'P0001';
  END IF;

  -- Capacity check
  SELECT COUNT(*) INTO v_confirmed_count
  FROM public.bookings b
  WHERE b.shift_id = p_shift_id AND b.status = 'confirmed';

  IF v_confirmed_count >= v_shift.workers_required THEN
    RAISE EXCEPTION 'SHIFT_FULL' USING ERRCODE = 'P0001';
  END IF;

  -- Professional account status
  SELECT p.account_status, pp.verification_status
  INTO v_account_status, v_verification_status
  FROM public.professional_profiles pp
  JOIN public.profiles p ON p.id = pp.user_id
  WHERE pp.id = p_professional_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'PROFESSIONAL_NOT_FOUND' USING ERRCODE = 'P0001';
  END IF;

  IF v_account_status != 'active' THEN
    RAISE EXCEPTION 'ACCOUNT_INACTIVE' USING ERRCODE = 'P0001';
  END IF;

  IF v_verification_status NOT IN ('approved', 'partial') THEN
    RAISE EXCEPTION 'PROFESSIONAL_NOT_VERIFIED' USING ERRCODE = 'P0001';
  END IF;

  -- Required credentials check
  IF EXISTS (
    SELECT 1
    FROM public.job_requirements jr
    WHERE jr.job_id = v_job.id
      AND jr.credential_type_id IS NOT NULL
      AND NOT EXISTS (
        SELECT 1 FROM public.credentials c
        WHERE c.professional_id = p_professional_id
          AND c.credential_type_id = jr.credential_type_id
          AND c.status = 'approved'
          AND (c.expiry_date IS NULL OR c.expiry_date >= v_shift.starts_at::DATE)
      )
  ) THEN
    RAISE EXCEPTION 'MISSING_CREDENTIAL' USING ERRCODE = 'P0001';
  END IF;

  -- Insert booking (exclusion constraint catches overlaps)
  BEGIN
    INSERT INTO public.bookings (
      shift_id, professional_id, organization_id, application_id,
      status, starts_at, ends_at, idempotency_key
    ) VALUES (
      p_shift_id, p_professional_id, p_organization_id, p_application_id,
      'confirmed', v_shift.starts_at, v_shift.ends_at, p_idempotency_key
    )
    RETURNING * INTO v_booking;
  EXCEPTION
    WHEN exclusion_violation THEN
      RAISE EXCEPTION 'PROFESSIONAL_OVERLAP' USING ERRCODE = 'P0001';
    WHEN unique_violation THEN
      RAISE EXCEPTION 'DUPLICATE_BOOKING' USING ERRCODE = 'P0001';
  END;

  -- Update shift status if full
  SELECT COUNT(*) INTO v_confirmed_count
  FROM public.bookings b
  WHERE b.shift_id = p_shift_id AND b.status = 'confirmed';

  IF v_confirmed_count >= v_shift.workers_required THEN
    UPDATE public.shifts SET status = 'filled' WHERE id = p_shift_id;
  END IF;

  -- Audit log
  INSERT INTO public.audit_logs (action, resource_type, resource_id, metadata)
  VALUES (
    'booking_confirmed',
    'bookings',
    v_booking.id,
    jsonb_build_object(
      'shift_id', p_shift_id,
      'professional_id', p_professional_id,
      'organization_id', p_organization_id
    )
  );

  RETURN v_booking;
END;
$$;

REVOKE ALL ON FUNCTION public.confirm_booking FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.confirm_booking TO authenticated;

COMMENT ON FUNCTION public.confirm_booking IS
  'Atomic booking confirmation with capacity lock, credential validation, and overlap prevention';
