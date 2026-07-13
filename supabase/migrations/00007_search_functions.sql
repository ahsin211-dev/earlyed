-- EarlyEd Platform: Search Functions (Server-side filtering)
-- Migration: 00007

CREATE OR REPLACE FUNCTION search_professionals(
  p_latitude double precision DEFAULT NULL,
  p_longitude double precision DEFAULT NULL,
  p_radius_km integer DEFAULT 50,
  p_skills uuid[] DEFAULT NULL,
  p_verification_status verification_status DEFAULT 'verified',
  p_min_experience integer DEFAULT NULL,
  p_limit integer DEFAULT 20,
  p_offset integer DEFAULT 0
)
RETURNS TABLE (
  professional_id uuid,
  user_id uuid,
  bio text,
  city text,
  years_experience integer,
  verification_status verification_status,
  distance_km double precision,
  total_count bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_search_point geography;
BEGIN
  -- Only org members and admins can search
  IF NOT is_account_active() THEN
    RAISE EXCEPTION 'UNAUTHORIZED';
  END IF;

  IF p_latitude IS NOT NULL AND p_longitude IS NOT NULL THEN
    v_search_point := ST_SetSRID(ST_MakePoint(p_longitude, p_latitude), 4326)::geography;
  END IF;

  RETURN QUERY
  WITH filtered AS (
    SELECT
      pp.id AS professional_id,
      pp.user_id,
      pp.bio,
      pp.location_city AS city,
      pp.years_experience,
      pp.verification_status,
      CASE
        WHEN v_search_point IS NOT NULL AND pp.location IS NOT NULL
        THEN ST_Distance(pp.location, v_search_point) / 1000.0
        ELSE NULL
      END AS distance_km
    FROM professional_profiles pp
    JOIN profiles p ON p.id = pp.user_id
    WHERE pp.is_public = true
    AND pp.verification_status = p_verification_status
    AND p.account_status = 'active'
    AND p.deleted_at IS NULL
    AND (p_min_experience IS NULL OR pp.years_experience >= p_min_experience)
    AND (
      v_search_point IS NULL
      OR pp.location IS NULL
      OR ST_DWithin(pp.location, v_search_point, p_radius_km * 1000)
    )
    AND (
      p_skills IS NULL
      OR EXISTS (
        SELECT 1 FROM professional_skills ps
        WHERE ps.professional_id = pp.id AND ps.skill_id = ANY(p_skills)
      )
    )
  )
  SELECT
    f.professional_id,
    f.user_id,
    f.bio,
    f.city,
    f.years_experience,
    f.verification_status,
    f.distance_km,
    COUNT(*) OVER() AS total_count
  FROM filtered f
  ORDER BY f.distance_km NULLS LAST, f.years_experience DESC
  LIMIT p_limit
  OFFSET p_offset;
END;
$$;

CREATE OR REPLACE FUNCTION search_opportunities(
  p_latitude double precision DEFAULT NULL,
  p_longitude double precision DEFAULT NULL,
  p_radius_km integer DEFAULT 50,
  p_starts_after timestamptz DEFAULT now(),
  p_job_type job_type DEFAULT NULL,
  p_limit integer DEFAULT 20,
  p_offset integer DEFAULT 0
)
RETURNS TABLE (
  shift_id uuid,
  job_id uuid,
  title text,
  organization_id uuid,
  trading_name text,
  starts_at timestamptz,
  ends_at timestamptz,
  pay_rate numeric,
  slots_available integer,
  distance_km double precision,
  total_count bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_search_point geography;
BEGIN
  IF NOT is_account_active() THEN
    RAISE EXCEPTION 'UNAUTHORIZED';
  END IF;

  IF p_latitude IS NOT NULL AND p_longitude IS NOT NULL THEN
    v_search_point := ST_SetSRID(ST_MakePoint(p_longitude, p_latitude), 4326)::geography;
  END IF;

  RETURN QUERY
  WITH filtered AS (
    SELECT
      s.id AS shift_id,
      j.id AS job_id,
      j.title,
      j.organization_id,
      o.trading_name,
      s.starts_at,
      s.ends_at,
      s.pay_rate,
      (s.slots_total - s.slots_filled) AS slots_available,
      CASE
        WHEN v_search_point IS NOT NULL AND ol.location IS NOT NULL
        THEN ST_Distance(ol.location, v_search_point) / 1000.0
        ELSE NULL
      END AS distance_km
    FROM shifts s
    JOIN jobs j ON j.id = s.job_id
    JOIN organizations o ON o.id = j.organization_id
    LEFT JOIN organization_locations ol ON ol.id = j.location_id
    WHERE j.status = 'published'
    AND s.status IN ('open', 'partially_filled')
    AND s.starts_at > p_starts_after
    AND (p_job_type IS NULL OR j.job_type = p_job_type)
    AND (
      v_search_point IS NULL
      OR ol.location IS NULL
      OR ST_DWithin(ol.location, v_search_point, p_radius_km * 1000)
    )
  )
  SELECT
    f.shift_id,
    f.job_id,
    f.title,
    f.organization_id,
    f.trading_name,
    f.starts_at,
    f.ends_at,
    f.pay_rate,
    f.slots_available,
    f.distance_km,
    COUNT(*) OVER() AS total_count
  FROM filtered f
  ORDER BY f.starts_at ASC, f.distance_km NULLS LAST
  LIMIT p_limit
  OFFSET p_offset;
END;
$$;

GRANT EXECUTE ON FUNCTION search_professionals TO authenticated;
GRANT EXECUTE ON FUNCTION search_opportunities TO authenticated;
