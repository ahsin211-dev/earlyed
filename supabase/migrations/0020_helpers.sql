-- 0020 — Authorization helper functions used by RLS policies and Edge Functions.
-- All are SECURITY DEFINER with a pinned search_path so they bypass RLS internally
-- (avoiding policy recursion) while centralizing authorization logic.

create or replace function app.current_user_id()
returns uuid
language sql
stable
as $$
  select auth.uid();
$$;

create or replace function app.is_active_user()
returns boolean
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.status = 'active'
  );
$$;

create or replace function app.has_platform_role(_role app_role)
returns boolean
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  select exists (
    select 1 from public.user_roles ur
    where ur.user_id = auth.uid() and ur.role = _role
  );
$$;

create or replace function app.is_platform_admin()
returns boolean
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  select app.has_platform_role('platform_admin');
$$;

create or replace function app.is_compliance_reviewer()
returns boolean
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  select app.has_platform_role('compliance_reviewer') or app.has_platform_role('platform_admin');
$$;

create or replace function app.is_finance_admin()
returns boolean
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  select app.has_platform_role('finance_support_admin') or app.has_platform_role('platform_admin');
$$;

create or replace function app.is_org_member(_org uuid)
returns boolean
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  select exists (
    select 1
    from public.organization_members m
    join public.profiles p on p.id = m.user_id
    where m.org_id = _org
      and m.user_id = auth.uid()
      and p.status = 'active'
  );
$$;

create or replace function app.has_org_role(_org uuid, _roles org_role[])
returns boolean
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  select exists (
    select 1
    from public.organization_members m
    join public.profiles p on p.id = m.user_id
    where m.org_id = _org
      and m.user_id = auth.uid()
      and m.role = any(_roles)
      and p.status = 'active'
  );
$$;

-- An organization may view a professional if there is an established relationship
-- (application, invitation, or booking) with an org the caller belongs to.
create or replace function app.can_view_professional(_pro uuid)
returns boolean
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  select
    _pro = auth.uid()
    or app.is_platform_admin()
    or app.is_compliance_reviewer()
    or exists (
      select 1
      from public.applications a
      join public.jobs j on j.id = a.job_id
      where a.professional_id = _pro and app.is_org_member(j.org_id)
    )
    or exists (
      select 1
      from public.invitations i
      join public.jobs j on j.id = i.job_id
      where i.professional_id = _pro and app.is_org_member(j.org_id)
    )
    or exists (
      select 1
      from public.bookings b
      where b.professional_id = _pro and app.is_org_member(b.org_id)
    );
$$;

-- Append-only audit writer. Called by Edge Functions (service role) and triggers.
create or replace function app.write_audit_log(
  _actor uuid,
  _action text,
  _resource_type text,
  _resource_id text,
  _before jsonb default null,
  _after jsonb default null,
  _metadata jsonb default '{}'::jsonb
) returns bigint
language plpgsql
security definer
set search_path = app, public, pg_temp
as $$
declare
  _id bigint;
begin
  insert into public.audit_logs(actor_id, action, resource_type, resource_id, before, after, metadata)
  values (_actor, _action, _resource_type, _resource_id, _before, _after, coalesce(_metadata, '{}'::jsonb))
  returning id into _id;
  return _id;
end;
$$;

-- Helpers are safe to expose to policy evaluation for both roles.
grant execute on function
  app.current_user_id(),
  app.is_active_user(),
  app.has_platform_role(app_role),
  app.is_platform_admin(),
  app.is_compliance_reviewer(),
  app.is_finance_admin(),
  app.is_org_member(uuid),
  app.has_org_role(uuid, org_role[]),
  app.can_view_professional(uuid),
  app.org_entitlement(uuid)
to anon, authenticated, service_role;

-- Audit writing is privileged; only the service role calls it directly.
revoke all on function app.write_audit_log(uuid, text, text, text, jsonb, jsonb, jsonb) from public;
grant execute on function app.write_audit_log(uuid, text, text, text, jsonb, jsonb, jsonb) to service_role;
