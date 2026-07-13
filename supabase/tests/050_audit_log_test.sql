-- Audit log immutability: append-only; no one (not even admin) can update/delete via client.
begin;

select tests.create_user('66666666-6666-6666-6666-666666666666', 'admin2@test.dev');
insert into user_roles(user_id, role) values ('66666666-6666-6666-6666-666666666666','platform_admin');

-- Write an audit entry via the privileged function (as the service role would).
select app.write_audit_log('66666666-6666-6666-6666-666666666666', 'test.action', 'thing', '1');
select tests.assert((select count(*) from audit_logs where action = 'test.action') = 1,
  'audit entry written via write_audit_log');

-- Admin can read audit logs.
set local role authenticated;
select tests.login('66666666-6666-6666-6666-666666666666');
select tests.assert((select count(*) from audit_logs) >= 1, 'admin can read audit logs');

-- Admin CANNOT update or delete audit logs (no such policy exists).
select tests.assert_throws(
  $$update audit_logs set action = 'tampered' where action = 'test.action'$$,
  'admin cannot update audit logs');
select tests.assert_throws(
  $$delete from audit_logs where action = 'test.action'$$,
  'admin cannot delete audit logs');
reset role;

rollback;
