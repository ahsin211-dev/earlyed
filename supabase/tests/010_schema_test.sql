-- Schema smoke tests: key tables, constraints, and indexes exist.
begin;

select tests.assert(
  (select count(*) from information_schema.tables
   where table_schema = 'public'
     and table_name in (
       'profiles','user_roles','professional_profiles','organizations',
       'organization_members','credentials','credential_documents','jobs','shifts',
       'applications','invitations','bookings','conversations','messages',
       'notifications','subscriptions','stripe_events','audit_logs'
     )) = 18,
  'all core tables present');

select tests.assert(
  exists (select 1 from pg_constraint where conname = 'bookings_no_overlap'),
  'booking overlap exclusion constraint exists');

select tests.assert(
  exists (select 1 from pg_indexes where indexname = 'idx_bookings_idem'),
  'booking idempotency unique index exists');

select tests.assert(
  exists (select 1 from pg_constraint where conname = 'applications_job_id_professional_id_key'),
  'duplicate-application unique constraint exists');

-- RLS enabled on a representative sensitive table.
select tests.assert(
  (select relrowsecurity and relforcerowsecurity from pg_class where relname = 'credentials'),
  'RLS enabled + forced on credentials');

select tests.assert(
  (select count(*) from pg_policies where schemaname = 'public' and tablename = 'audit_logs'
     and cmd in ('INSERT','UPDATE','DELETE')) = 0,
  'audit_logs has no client write policy (append-only)');

select tests.assert(
  (select count(*) from credential_types) >= 10,
  'credential_types seeded');

rollback;
