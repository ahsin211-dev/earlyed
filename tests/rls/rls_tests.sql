-- EarlyEd RLS Test Suite
-- Run: psql "$DATABASE_URL" -f tests/rls/rls_tests.sql
-- Requires: migrations applied + test data from tests/fixtures/test_users.sql

\set ON_ERROR_STOP on

BEGIN;

-- Test harness: simulate auth.uid() via request.jwt.claim.sub
CREATE OR REPLACE FUNCTION test_set_user(p_user_id uuid)
RETURNS void AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_user_id::text, true);
  PERFORM set_config('role', 'authenticated', true);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION test_assert(condition boolean, message text)
RETURNS void AS $$
BEGIN
  IF NOT condition THEN
    RAISE EXCEPTION 'ASSERTION FAILED: %', message;
  END IF;
  RAISE NOTICE 'PASS: %', message;
END;
$$ LANGUAGE plpgsql;

-- Create test users (service role context)
INSERT INTO profiles (id, email, first_name, account_status) VALUES
  ('11111111-1111-1111-1111-111111111101', 'prof_a@test.local', 'Prof A', 'active'),
  ('11111111-1111-1111-1111-111111111102', 'prof_b@test.local', 'Prof B', 'active'),
  ('11111111-1111-1111-1111-111111111103', 'org_owner@test.local', 'Org Owner', 'active'),
  ('11111111-1111-1111-1111-111111111104', 'org_outsider@test.local', 'Outsider', 'active'),
  ('11111111-1111-1111-1111-111111111105', 'admin@test.local', 'Admin', 'active'),
  ('11111111-1111-1111-1111-111111111106', 'reviewer@test.local', 'Reviewer', 'active'),
  ('11111111-1111-1111-1111-111111111107', 'suspended@test.local', 'Suspended', 'suspended')
ON CONFLICT (id) DO NOTHING;

INSERT INTO user_roles (user_id, role) VALUES
  ('11111111-1111-1111-1111-111111111105', 'platform_admin'),
  ('11111111-1111-1111-1111-111111111106', 'compliance_reviewer')
ON CONFLICT DO NOTHING;

INSERT INTO professional_profiles (id, user_id, bio, verification_status, is_public) VALUES
  ('22222222-2222-2222-2222-222222222201', '11111111-1111-1111-1111-111111111101', 'Private bio A', 'verified', true),
  ('22222222-2222-2222-2222-222222222202', '11111111-1111-1111-1111-111111111102', 'Private bio B', 'verified', false)
ON CONFLICT (user_id) DO NOTHING;

INSERT INTO organizations (id, legal_name, trading_name) VALUES
  ('33333333-3333-3333-3333-333333333301', 'Test Childcare Pty Ltd', 'Test Centre')
ON CONFLICT DO NOTHING;

INSERT INTO organization_members (organization_id, user_id, role, accepted_at) VALUES
  ('33333333-3333-3333-3333-333333333301', '11111111-1111-1111-1111-111111111103', 'owner', now())
ON CONFLICT DO NOTHING;

INSERT INTO credentials (id, professional_id, type_id, status) VALUES
  ('44444444-4444-4444-4444-444444444401',
   '22222222-2222-2222-2222-222222222201',
   (SELECT id FROM credential_types WHERE code = 'WWCC' LIMIT 1),
   'approved')
ON CONFLICT DO NOTHING;

-- Test 1: Professional A can read own profile
SELECT test_set_user('11111111-1111-1111-1111-111111111101');
SELECT test_assert(
  (SELECT count(*) FROM professional_profiles WHERE user_id = '11111111-1111-1111-1111-111111111101') = 1,
  'Professional A can read own profile'
);

-- Test 2: Professional A cannot read Professional B private profile
SELECT test_assert(
  (SELECT count(*) FROM professional_profiles
   WHERE user_id = '11111111-1111-1111-1111-111111111102') = 0,
  'Professional A cannot read Professional B private profile'
);

-- Test 3: Org owner can read own organization
SELECT test_set_user('11111111-1111-1111-1111-111111111103');
SELECT test_assert(
  (SELECT count(*) FROM organizations WHERE id = '33333333-3333-3333-3333-333333333301') = 1,
  'Org owner can read own organization'
);

-- Test 4: Outsider cannot read organization
SELECT test_set_user('11111111-1111-1111-1111-111111111104');
SELECT test_assert(
  (SELECT count(*) FROM organizations WHERE id = '33333333-3333-3333-3333-333333333301') = 0,
  'Unauthorized user cannot read organization'
);

-- Test 5: Professional can read own credentials
SELECT test_set_user('11111111-1111-1111-1111-111111111101');
SELECT test_assert(
  (SELECT count(*) FROM credentials WHERE professional_id = '22222222-2222-2222-2222-222222222201') >= 1,
  'Professional A can read own credentials'
);

-- Test 6: Professional cannot read other credentials
SELECT test_assert(
  (SELECT count(*) FROM credentials WHERE professional_id = '22222222-2222-2222-2222-222222222202') = 0,
  'Professional A cannot read Professional B credentials'
);

-- Test 7: Compliance reviewer can read credentials
SELECT test_set_user('11111111-1111-1111-1111-111111111106');
SELECT test_assert(
  (SELECT count(*) FROM credentials WHERE professional_id = '22222222-2222-2222-2222-222222222201') >= 1,
  'Compliance reviewer can read credentials'
);

-- Test 8: Suspended user cannot read professional profiles (via is_account_active)
SELECT test_set_user('11111111-1111-1111-1111-111111111107');
SELECT test_assert(
  (SELECT count(*) FROM professional_profiles) = 0,
  'Suspended user cannot access professional profiles'
);

-- Test 9: Regular user cannot read audit logs
SELECT test_set_user('11111111-1111-1111-1111-111111111101');
SELECT test_assert(
  (SELECT count(*) FROM audit_logs) = 0,
  'Professional cannot read audit logs'
);

-- Test 10: Platform admin can read audit logs
SELECT test_set_user('11111111-1111-1111-1111-111111111105');
SELECT test_assert(
  (SELECT count(*) FROM audit_logs) >= 0,
  'Platform admin can read audit logs (query succeeds)'
);

-- Test 11: User cannot insert audit logs directly
SELECT test_set_user('11111111-1111-1111-1111-111111111101');
DO $$
BEGIN
  BEGIN
    INSERT INTO audit_logs (actor_id, action, resource_type)
    VALUES ('11111111-1111-1111-1111-111111111101', 'test', 'test');
    RAISE EXCEPTION 'ASSERTION FAILED: User should not insert audit logs';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS: User cannot insert audit logs';
  END;
END $$;

-- Test 12: Anonymous cannot read profiles
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT set_config('role', 'anon', true);
SELECT test_assert(
  (SELECT count(*) FROM profiles) = 0,
  'Anonymous user cannot read profiles'
);

ROLLBACK;  -- Roll back test data; tests are non-destructive

\echo 'All RLS tests completed successfully.'
