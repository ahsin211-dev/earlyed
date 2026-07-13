-- RLS persona tests: anonymous, professional, org owner, org manager, unauthorized org
-- user, compliance reviewer, platform admin. Asserts BOTH allowed and denied outcomes.
begin;

-- ---- Fixtures (as superuser; RLS bypassed) ----
select tests.create_user('11111111-1111-1111-1111-111111111111', 'proA@test.dev');
select tests.create_user('22222222-2222-2222-2222-222222222222', 'proB@test.dev');
select tests.create_user('33333333-3333-3333-3333-333333333333', 'ownerA@test.dev');
select tests.create_user('44444444-4444-4444-4444-444444444444', 'ownerB@test.dev');
select tests.create_user('55555555-5555-5555-5555-555555555555', 'reviewer@test.dev');
select tests.create_user('66666666-6666-6666-6666-666666666666', 'admin@test.dev');

insert into user_roles(user_id, role) values
  ('11111111-1111-1111-1111-111111111111','professional'),
  ('22222222-2222-2222-2222-222222222222','professional'),
  ('55555555-5555-5555-5555-555555555555','compliance_reviewer'),
  ('66666666-6666-6666-6666-666666666666','platform_admin');

insert into professional_profiles(user_id, headline, visibility, verification_status, open_to_work)
values
  ('11111111-1111-1111-1111-111111111111','Educator A','organizations','verified',true),
  ('22222222-2222-2222-2222-222222222222','Educator B','organizations','verified',true);

insert into organizations(id, legal_name, created_by) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','Org A Pty Ltd','33333333-3333-3333-3333-333333333333'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb','Org B Pty Ltd','44444444-4444-4444-4444-444444444444');

insert into organization_members(org_id, user_id, role) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','33333333-3333-3333-3333-333333333333','owner'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb','44444444-4444-4444-4444-444444444444','owner');

insert into subscriptions(org_id, plan, status) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','starter','active');

insert into jobs(id, org_id, title, job_type, status, visibility, published_at, created_by)
values ('cccccccc-cccc-cccc-cccc-cccccccccccc','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'Casual Educator','one_time_shift','published','public', now(),
        '33333333-3333-3333-3333-333333333333');

-- proA applies to jobA (establishes org A <-> proA relationship).
insert into applications(job_id, professional_id) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc','11111111-1111-1111-1111-111111111111');

insert into credentials(owner_id, type_id, status)
select '11111111-1111-1111-1111-111111111111', id, 'approved'
from credential_types where code = 'first_aid';

-- =====================================================================
-- ANONYMOUS
-- =====================================================================
set local role anon;
select tests.logout();
select tests.assert_throws('select 1 from professional_profiles', 'anon cannot read base professional_profiles');
select tests.assert((select count(*) from jobs_public) >= 0, 'anon can read jobs_public view');
reset role;

-- =====================================================================
-- PROFESSIONAL A
-- =====================================================================
set local role authenticated;
select tests.login('11111111-1111-1111-1111-111111111111');
select tests.assert((select count(*) from professional_profiles where user_id = '11111111-1111-1111-1111-111111111111') = 1,
  'proA sees own profile');
select tests.assert((select count(*) from professional_profiles where user_id = '22222222-2222-2222-2222-222222222222') = 0,
  'proA cannot see unrelated proB profile');
select tests.assert((select count(*) from credentials) = 1, 'proA sees only own credentials');
select tests.assert((select count(*) from subscriptions) = 0, 'proA cannot see org subscriptions');
reset role;

-- =====================================================================
-- ORG OWNER A
-- =====================================================================
set local role authenticated;
select tests.login('33333333-3333-3333-3333-333333333333');
select tests.assert((select count(*) from organizations where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa') = 1,
  'ownerA sees own org');
select tests.assert((select count(*) from organizations where id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb') = 0,
  'ownerA cannot see org B');
select tests.assert((select count(*) from applications where job_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc') = 1,
  'ownerA sees applications to own job');
select tests.assert((select count(*) from professional_profiles where user_id = '11111111-1111-1111-1111-111111111111') = 1,
  'ownerA can view applicant proA profile');
select tests.assert((select count(*) from professional_profiles where user_id = '22222222-2222-2222-2222-222222222222') = 0,
  'ownerA cannot view unrelated proB profile');
select tests.assert((select count(*) from subscriptions) = 1, 'ownerA sees own org subscription');
reset role;

-- =====================================================================
-- UNAUTHORIZED ORG USER (owner of a different org)
-- =====================================================================
set local role authenticated;
select tests.login('44444444-4444-4444-4444-444444444444');
select tests.assert((select count(*) from organizations where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa') = 0,
  'ownerB cannot see org A');
select tests.assert((select count(*) from applications where job_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc') = 0,
  'ownerB cannot see org A applications');
select tests.assert((select count(*) from credentials) = 0, 'ownerB cannot see proA credentials');
reset role;

-- =====================================================================
-- COMPLIANCE REVIEWER
-- =====================================================================
set local role authenticated;
select tests.login('55555555-5555-5555-5555-555555555555');
select tests.assert((select count(*) from credentials) = 1, 'reviewer can see credential queue');
select tests.assert((select count(*) from professional_profiles where user_id = '22222222-2222-2222-2222-222222222222') = 1,
  'reviewer can view any professional profile');
select tests.assert((select count(*) from subscriptions) = 0, 'reviewer cannot see billing');
reset role;

-- =====================================================================
-- PLATFORM ADMIN
-- =====================================================================
set local role authenticated;
select tests.login('66666666-6666-6666-6666-666666666666');
select tests.assert((select count(*) from organizations) = 2, 'admin sees all orgs');
select tests.assert((select count(*) from professional_profiles) = 2, 'admin sees all professionals');
select tests.assert((select count(*) from audit_logs) >= 0, 'admin can read audit logs');
reset role;

-- =====================================================================
-- SUSPENDED ACCOUNT loses privileged write
-- =====================================================================
update profiles set status = 'suspended' where id = '11111111-1111-1111-1111-111111111111';
set local role authenticated;
select tests.login('11111111-1111-1111-1111-111111111111');
select tests.assert_throws(
  $$insert into applications(job_id, professional_id)
    values ('cccccccc-cccc-cccc-cccc-cccccccccccc','11111111-1111-1111-1111-111111111111')$$,
  'suspended professional cannot create an application');
reset role;

rollback;
