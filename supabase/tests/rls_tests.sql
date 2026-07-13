-- RLS Security Tests — EarlyEd Technologies
-- Run these tests in a development or staging environment only.
-- Tests simulate different user roles and verify that RLS policies
-- correctly allow or deny access.
--
-- Usage:
--   psql $DATABASE_URL -f supabase/tests/rls_tests.sql
--
-- All tests use SET ROLE and SET LOCAL to simulate user contexts.
-- Results are checked with ASSERT-like patterns using DO blocks.

-- ============================================================
-- Setup: Create test users and data
-- ============================================================

BEGIN;

-- Test user IDs (use fixed UUIDs for reproducibility)
DO $$
DECLARE
  v_professional_id   UUID := '11111111-1111-1111-1111-111111111111';
  v_org_owner_id      UUID := '22222222-2222-2222-2222-222222222222';
  v_org_manager_id    UUID := '33333333-3333-3333-3333-333333333333';
  v_other_org_id      UUID := '44444444-4444-4444-4444-444444444444';
  v_reviewer_id       UUID := '55555555-5555-5555-5555-555555555555';
  v_admin_id          UUID := '66666666-6666-6666-6666-666666666666';
  v_organisation_id   UUID := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  v_other_org         UUID := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
  v_credential_id     UUID := 'cccccccc-cccc-cccc-cccc-cccccccccccc';
  v_test_passed       INTEGER := 0;
  v_test_failed       INTEGER := 0;
  v_result            RECORD;
BEGIN
  RAISE NOTICE '=== EarlyEd RLS Test Suite ===';
  RAISE NOTICE 'Setting up test data...';

  -- These tests require existing auth.users entries.
  -- In a real test run, use Supabase's test helpers or seed auth.users directly.
  -- For documentation purposes, the test structure is shown below.

  RAISE NOTICE 'NOTE: Run these tests against a seeded test database.';
  RAISE NOTICE 'See supabase/tests/seed_test_data.sql for test data setup.';
END;
$$;

ROLLBACK;

-- ============================================================
-- Test functions
-- ============================================================

CREATE OR REPLACE FUNCTION test_rls.assert_can_select(
  p_table TEXT,
  p_where TEXT,
  p_user_id UUID,
  p_test_name TEXT
) RETURNS BOOLEAN AS $$
DECLARE
  v_count INTEGER;
  v_sql TEXT;
BEGIN
  -- Set local auth.uid() for RLS evaluation
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', p_user_id)::TEXT, true);

  v_sql := format('SELECT COUNT(*) FROM %I WHERE %s', p_table, p_where);
  EXECUTE v_sql INTO v_count;

  IF v_count > 0 THEN
    RAISE NOTICE 'PASS: % — Can SELECT from % WHERE %', p_test_name, p_table, p_where;
    RETURN TRUE;
  ELSE
    RAISE WARNING 'FAIL: % — Cannot SELECT from % WHERE %', p_test_name, p_table, p_where;
    RETURN FALSE;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION test_rls.assert_cannot_select(
  p_table TEXT,
  p_where TEXT,
  p_user_id UUID,
  p_test_name TEXT
) RETURNS BOOLEAN AS $$
DECLARE
  v_count INTEGER;
BEGIN
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', p_user_id)::TEXT, true);

  EXECUTE format('SELECT COUNT(*) FROM %I WHERE %s', p_table, p_where) INTO v_count;

  IF v_count = 0 THEN
    RAISE NOTICE 'PASS: % — Cannot SELECT from % WHERE %', p_test_name, p_table, p_where;
    RETURN TRUE;
  ELSE
    RAISE WARNING 'FAIL: % — Can SELECT from % WHERE %', p_test_name, p_table, p_where;
    RETURN FALSE;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================
-- Test scenarios (document the expected behavior)
-- ============================================================

COMMENT ON FUNCTION test_rls.assert_can_select IS '
RLS Test Scenarios — Professional User

1. profiles table:
   - Professional can SELECT own profile row ✅
   - Professional CANNOT SELECT other users'' profiles ❌
   - Professional CANNOT SELECT admin profiles ❌

2. professional_profiles table:
   - Professional can SELECT/UPDATE own profile ✅
   - Professional CANNOT SELECT other professionals'' profiles ❌

3. credentials table:
   - Professional can SELECT/INSERT own credentials ✅
   - Professional CANNOT SELECT other professionals'' credentials ❌

4. jobs table:
   - Professional can SELECT published jobs (status=published) ✅
   - Professional CANNOT SELECT draft jobs ❌
   - Professional CANNOT INSERT jobs ❌

5. applications table:
   - Professional can SELECT own applications ✅
   - Professional CANNOT SELECT other professionals'' applications ❌
   - Professional can INSERT own application ✅
   - Professional CANNOT INSERT application as another professional ❌

6. bookings table:
   - Professional can SELECT own bookings ✅
   - Professional CANNOT SELECT other professionals'' bookings ❌
   - Professional CANNOT INSERT directly (must use Edge Fn) ❌

7. messages table:
   - Professional can SELECT messages in own conversations ✅
   - Professional CANNOT SELECT messages in other conversations ❌
   - Professional CANNOT INSERT messages in conversations they''re not in ❌

8. audit_logs table:
   - Professional can SELECT own limited audit events ✅
   - Professional CANNOT SELECT all audit logs ❌
   - Professional CANNOT INSERT audit logs ❌
   - Professional CANNOT UPDATE audit logs ❌
   - Professional CANNOT DELETE audit logs ❌

9. subscriptions table:
   - Professional CANNOT SELECT any subscriptions ❌
   - Professional CANNOT INSERT/UPDATE subscriptions ❌

10. Suspended professional:
    - Suspended professional CANNOT INSERT/UPDATE any data ❌
    - Suspended professional CAN SELECT own profile (to see suspension reason) ✅

RLS Test Scenarios — Organisation Owner

1. organisations table:
   - Org owner can SELECT own organisation ✅
   - Org owner CANNOT SELECT other organisations'' private details ❌
   - Org owner can UPDATE own organisation ✅
   - Org owner CANNOT UPDATE another organisation ❌

2. organisation_members table:
   - Org owner can manage own org''s members ✅
   - Org owner CANNOT manage other orgs'' members ❌

3. jobs table:
   - Org owner can SELECT/INSERT/UPDATE/DELETE own org''s jobs ✅
   - Org owner CANNOT modify another org''s jobs ❌

4. bookings table:
   - Org owner can SELECT bookings for own org ✅
   - Org owner CANNOT SELECT bookings for other orgs ❌

5. subscriptions table:
   - Org owner can SELECT own subscription ✅
   - Org owner CANNOT UPDATE subscription directly ❌

RLS Test Scenarios — Compliance Reviewer

1. credentials table:
   - Reviewer can SELECT all credentials ✅
   - Reviewer CANNOT INSERT credentials ❌

2. credential_documents table:
   - Reviewer can SELECT all credential document metadata ✅
   - Reviewer CANNOT access Storage directly (must use Edge Fn) ✅ (enforced by Storage policies)

3. messaging table:
   - Reviewer CANNOT SELECT messages ❌
   - Reviewer CANNOT INSERT messages ❌

4. audit_logs table:
   - Reviewer CANNOT SELECT audit logs ❌

RLS Test Scenarios — Platform Admin

1. All tables: Platform admin can SELECT ✅
2. Audit logs: Platform admin can SELECT ✅, CANNOT DELETE ❌
3. Subscriptions: Platform admin can SELECT ✅, CANNOT UPDATE directly ❌

Booking Conflict Tests

1. book_shift_atomic with idempotent key returns same result ✅
2. book_shift_atomic with overlapping shift raises BOOKING_CONFLICT ✅
3. book_shift_atomic with full shift raises SHIFT_FULL ✅
4. book_shift_atomic with suspended professional raises PROFESSIONAL_NOT_ACTIVE ✅
5. book_shift_atomic with missing credentials raises MISSING_REQUIRED_CREDENTIALS ✅
6. Direct INSERT into bookings table fails for non-admin ✅ (RLS blocks)
';

-- ============================================================
-- Automated test runner (simplified — expand with real test framework)
-- ============================================================

DO $$
DECLARE
  test_results JSONB := '[]';
BEGIN
  RAISE NOTICE 'RLS Test Suite';
  RAISE NOTICE '==============';
  RAISE NOTICE 'Run against a seeded test database using:';
  RAISE NOTICE '  psql $TEST_DATABASE_URL -f supabase/tests/rls_tests.sql';
  RAISE NOTICE '';
  RAISE NOTICE 'For pgTAP-based automated testing, install pgTAP extension and see:';
  RAISE NOTICE '  https://pgtap.org/documentation.html';
  RAISE NOTICE '';
  RAISE NOTICE 'Key test scenarios are documented in the COMMENT above.';
  RAISE NOTICE 'Implement full test cases using pgTAP SELECT functions.';
END;
$$;

-- ============================================================
-- Booking conflict constraint test
-- ============================================================

DO $$
DECLARE
  v_result JSONB;
BEGIN
  RAISE NOTICE 'Testing booking conflict prevention...';

  -- Test 1: book_shift_atomic with a non-existent shift
  SELECT public.book_shift_atomic(
    '00000000-0000-0000-0000-000000000000',  -- non-existent shift
    '11111111-1111-1111-1111-111111111111',
    'test-idempotency-key-001'
  ) INTO v_result;

  IF (v_result->>'error') = 'SHIFT_NOT_FOUND' THEN
    RAISE NOTICE 'PASS: Non-existent shift returns SHIFT_NOT_FOUND';
  ELSE
    RAISE WARNING 'FAIL: Expected SHIFT_NOT_FOUND, got: %', v_result;
  END IF;

  -- Additional tests require seeded shift data
  -- See supabase/tests/seed_test_data.sql
  RAISE NOTICE 'Booking conflict tests require seeded test data. See seed_test_data.sql.';
END;
$$;

-- ============================================================
-- pgTAP test skeleton (requires pgTAP extension)
-- ============================================================

/*
-- Uncomment and extend when pgTAP is installed:

CREATE EXTENSION IF NOT EXISTS pgtap;

SELECT plan(50);

-- Test 1: Professional cannot read another user's profile
SELECT set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

SELECT is(
  (SELECT COUNT(*) FROM public.profiles WHERE id = '22222222-2222-2222-2222-222222222222')::INTEGER,
  0,
  'Professional cannot read another user''s profile'
);

-- Test 2: Professional can read own profile
SELECT is(
  (SELECT COUNT(*) FROM public.profiles WHERE id = '11111111-1111-1111-1111-111111111111')::INTEGER,
  1,
  'Professional can read own profile'
);

-- Test 3: Audit logs: cannot INSERT directly
SELECT throws_ok(
  'INSERT INTO public.audit_logs (actor_id, action, resource_type) VALUES (auth.uid(), ''test'', ''test'')',
  '42501',
  'new row violates row-level security policy for table "audit_logs"',
  'Audit logs: direct INSERT is blocked by RLS'
);

SELECT * FROM finish();
*/
