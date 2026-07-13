-- RLS Test: Anonymous access denied
-- Run with: psql -f supabase/tests/rls/001_anon_access.test.sql

BEGIN;

-- All sensitive tables should deny anon when RLS enabled
DO $$
DECLARE
  t TEXT;
  tables TEXT[] := ARRAY[
    'profiles', 'professional_profiles', 'organizations',
    'credentials', 'credential_documents', 'bookings',
    'messages', 'subscriptions', 'audit_logs'
  ];
BEGIN
  FOREACH t IN ARRAY tables LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_class c
      JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE n.nspname = 'public' AND c.relname = t AND c.relrowsecurity = TRUE
    ) THEN
      RAISE EXCEPTION 'RLS not enabled on %', t;
    END IF;
  END LOOP;
  RAISE NOTICE 'PASS: RLS enabled on all sensitive tables';
END $$;

ROLLBACK;
