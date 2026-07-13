-- 0022 — Row-Level Security: deny-by-default on every user-sensitive table.
-- Privileged writes (roles, bookings, billing, verification, audit) have NO client
-- write policy and are performed by the service role via Edge Functions.

-- Base DML grants; RLS then restricts which rows are visible/mutable.
grant select, insert, update, delete on
  profiles, professional_profiles, professional_references,
  organizations, organization_locations,
  credentials, credential_documents, verification_reviews,
  jobs, shifts, job_requirements, applications, invitations, bookings,
  availability_rules, availability_exceptions,
  conversations, conversation_members, messages, message_attachments,
  notifications, notification_preferences,
  deletion_requests, data_exports, support_cases
to authenticated;

-- Read-only-for-clients tables. Any write attempt is hard-denied at the privilege level;
-- privileged writes happen via Edge Functions (service role, which bypasses these grants).
grant select on
  user_roles, consent_records, organization_members,
  subscriptions, stripe_events, reports, audit_logs, notification_deliveries
to authenticated;
grant insert on consent_records to authenticated; -- users record their own consent

grant select on credential_types to authenticated, anon;
grant usage, select on all sequences in schema public to authenticated;

-- Enable + force RLS everywhere (superuser and bypassrls service role still bypass).
do $$
declare t text;
begin
  foreach t in array array[
    'profiles','user_roles','consent_records','professional_profiles','professional_references',
    'organizations','organization_members','organization_locations',
    'credential_types','credentials','credential_documents','verification_reviews',
    'jobs','shifts','job_requirements','applications','invitations','bookings',
    'availability_rules','availability_exceptions',
    'conversations','conversation_members','messages','message_attachments',
    'notifications','notification_preferences','notification_deliveries',
    'subscriptions','stripe_events','audit_logs',
    'deletion_requests','data_exports','reports','support_cases'
  ] loop
    execute format('alter table %I enable row level security;', t);
    execute format('alter table %I force row level security;', t);
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- profiles
-- ---------------------------------------------------------------------------
create policy profiles_select_self on profiles for select
  using (id = auth.uid());
create policy profiles_select_linked on profiles for select
  using (app.is_platform_admin() or app.is_compliance_reviewer() or app.can_view_professional(id));
create policy profiles_insert_self on profiles for insert
  with check (id = auth.uid());
create policy profiles_update_self on profiles for update
  using (id = auth.uid()) with check (id = auth.uid());
create policy profiles_update_admin on profiles for update
  using (app.is_platform_admin()) with check (app.is_platform_admin());

-- Prevent a user from changing privileged columns on their own profile.
create or replace function app.guard_profile_update()
returns trigger language plpgsql security definer set search_path = app, public, pg_temp as $$
begin
  if app.is_platform_admin() then
    return new;
  end if;
  if new.status is distinct from old.status
     or new.email is distinct from old.email
     or new.suspended_at is distinct from old.suspended_at then
    raise exception 'privileged profile fields may only be changed by an administrator'
      using errcode = 'insufficient_privilege';
  end if;
  return new;
end;
$$;
create trigger trg_profiles_guard
  before update on profiles
  for each row execute function app.guard_profile_update();

-- ---------------------------------------------------------------------------
-- user_roles — read own/admin; writes are service-role only (no write policy).
-- ---------------------------------------------------------------------------
create policy user_roles_select_self on user_roles for select
  using (user_id = auth.uid() or app.is_platform_admin());

-- ---------------------------------------------------------------------------
-- consent_records
-- ---------------------------------------------------------------------------
create policy consent_select on consent_records for select
  using (user_id = auth.uid() or app.is_platform_admin());
create policy consent_insert on consent_records for insert
  with check (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- professional_profiles
-- ---------------------------------------------------------------------------
create policy prof_select_self on professional_profiles for select
  using (user_id = auth.uid());
create policy prof_select_linked on professional_profiles for select
  using (app.can_view_professional(user_id));
create policy prof_insert_self on professional_profiles for insert
  with check (user_id = auth.uid());
create policy prof_update_self on professional_profiles for update
  using (user_id = auth.uid() and app.is_active_user())
  with check (user_id = auth.uid());
create policy prof_delete_self on professional_profiles for delete
  using (user_id = auth.uid());

create policy profref_select on professional_references for select
  using (professional_id = auth.uid() or app.can_view_professional(professional_id));
create policy profref_write on professional_references for all
  using (professional_id = auth.uid())
  with check (professional_id = auth.uid());

-- ---------------------------------------------------------------------------
-- organizations & members & locations
-- ---------------------------------------------------------------------------
create policy org_select on organizations for select
  using (app.is_org_member(id) or app.is_platform_admin() or app.is_compliance_reviewer());
create policy org_insert on organizations for insert
  with check (created_by = auth.uid() and app.is_active_user());
create policy org_update on organizations for update
  using (app.has_org_role(id, array['owner','manager']::org_role[]) and app.is_active_user())
  with check (app.has_org_role(id, array['owner','manager']::org_role[]));
create policy org_delete on organizations for delete
  using (app.has_org_role(id, array['owner']::org_role[]));

-- Member rows are readable by the org; writes go through Edge Functions (service role)
-- to preserve the "at least one owner" invariant and role-change rules.
create policy orgmem_select on organization_members for select
  using (app.is_org_member(org_id) or app.is_platform_admin());

create policy orgloc_select on organization_locations for select
  using (app.is_org_member(org_id) or app.is_platform_admin());
create policy orgloc_write on organization_locations for all
  using (app.has_org_role(org_id, array['owner','manager']::org_role[]))
  with check (app.has_org_role(org_id, array['owner','manager']::org_role[]));

-- ---------------------------------------------------------------------------
-- credential_types (lookup) — readable by all; admin writes only.
-- ---------------------------------------------------------------------------
create policy credtype_select on credential_types for select using (true);
create policy credtype_write on credential_types for all
  using (app.is_platform_admin()) with check (app.is_platform_admin());

-- ---------------------------------------------------------------------------
-- credentials & documents & reviews
-- ---------------------------------------------------------------------------
create policy cred_select on credentials for select
  using (owner_id = auth.uid() or app.is_compliance_reviewer());
create policy cred_insert on credentials for insert
  with check (owner_id = auth.uid() and app.is_active_user());
create policy cred_update_owner on credentials for update
  using (owner_id = auth.uid() and status in ('draft','submitted','renewal_required'))
  with check (owner_id = auth.uid());
create policy cred_update_reviewer on credentials for update
  using (app.is_compliance_reviewer()) with check (app.is_compliance_reviewer());
create policy cred_delete_owner on credentials for delete
  using (owner_id = auth.uid());

create policy creddoc_select on credential_documents for select
  using (
    exists (select 1 from credentials c where c.id = credential_id and c.owner_id = auth.uid())
    or app.is_compliance_reviewer()
  );
create policy creddoc_insert on credential_documents for insert
  with check (
    uploaded_by = auth.uid()
    and exists (select 1 from credentials c where c.id = credential_id and c.owner_id = auth.uid())
  );
create policy creddoc_delete on credential_documents for delete
  using (exists (select 1 from credentials c where c.id = credential_id and c.owner_id = auth.uid()));

create policy review_select on verification_reviews for select
  using (
    app.is_compliance_reviewer()
    or exists (select 1 from credentials c where c.id = credential_id and c.owner_id = auth.uid())
  );
create policy review_insert on verification_reviews for insert
  with check (app.is_compliance_reviewer() and reviewer_id = auth.uid());

-- ---------------------------------------------------------------------------
-- jobs / shifts / requirements
-- ---------------------------------------------------------------------------
create policy jobs_select on jobs for select
  using (
    (status = 'published' and visibility in ('public','invite_only') and deleted_at is null)
    or app.is_org_member(org_id)
    or app.is_platform_admin()
    or app.is_compliance_reviewer()
  );
create policy jobs_write on jobs for all
  using (app.has_org_role(org_id, array['owner','manager','recruiter']::org_role[]))
  with check (app.has_org_role(org_id, array['owner','manager','recruiter']::org_role[]));

create policy shifts_select on shifts for select
  using (
    exists (
      select 1 from jobs j where j.id = job_id and (
        (j.status = 'published' and j.deleted_at is null)
        or app.is_org_member(j.org_id) or app.is_platform_admin()
      )
    )
  );
create policy shifts_write on shifts for all
  using (exists (select 1 from jobs j where j.id = job_id and app.has_org_role(j.org_id, array['owner','manager','recruiter']::org_role[])))
  with check (exists (select 1 from jobs j where j.id = job_id and app.has_org_role(j.org_id, array['owner','manager','recruiter']::org_role[])));

create policy jobreq_select on job_requirements for select
  using (
    exists (
      select 1 from jobs j where j.id = job_id and (
        (j.status = 'published' and j.deleted_at is null)
        or app.is_org_member(j.org_id) or app.is_platform_admin()
      )
    )
  );
create policy jobreq_write on job_requirements for all
  using (exists (select 1 from jobs j where j.id = job_id and app.has_org_role(j.org_id, array['owner','manager','recruiter']::org_role[])))
  with check (exists (select 1 from jobs j where j.id = job_id and app.has_org_role(j.org_id, array['owner','manager','recruiter']::org_role[])));

-- ---------------------------------------------------------------------------
-- applications / invitations / bookings
-- ---------------------------------------------------------------------------
create policy app_select on applications for select
  using (
    professional_id = auth.uid()
    or exists (select 1 from jobs j where j.id = job_id and app.is_org_member(j.org_id))
    or app.is_platform_admin()
  );
create policy app_insert on applications for insert
  with check (professional_id = auth.uid() and app.is_active_user() and app.has_platform_role('professional'));
create policy app_update_self on applications for update
  using (professional_id = auth.uid()) with check (professional_id = auth.uid());
create policy app_update_org on applications for update
  using (exists (select 1 from jobs j where j.id = job_id and app.has_org_role(j.org_id, array['owner','manager','recruiter']::org_role[])))
  with check (exists (select 1 from jobs j where j.id = job_id and app.has_org_role(j.org_id, array['owner','manager','recruiter']::org_role[])));

create policy inv_select on invitations for select
  using (
    professional_id = auth.uid()
    or exists (select 1 from jobs j where j.id = job_id and app.is_org_member(j.org_id))
    or app.is_platform_admin()
  );
create policy inv_insert_org on invitations for insert
  with check (exists (select 1 from jobs j where j.id = job_id and app.has_org_role(j.org_id, array['owner','manager','recruiter']::org_role[])));
create policy inv_update_self on invitations for update
  using (professional_id = auth.uid()) with check (professional_id = auth.uid());
create policy inv_update_org on invitations for update
  using (exists (select 1 from jobs j where j.id = job_id and app.has_org_role(j.org_id, array['owner','manager','recruiter']::org_role[])))
  with check (exists (select 1 from jobs j where j.id = job_id and app.has_org_role(j.org_id, array['owner','manager','recruiter']::org_role[])));

-- Bookings are created only via app.accept_booking (service role). Clients may read and
-- update status (transitions validated by trigger).
create policy booking_select on bookings for select
  using (professional_id = auth.uid() or app.is_org_member(org_id) or app.is_platform_admin());
create policy booking_update_org on bookings for update
  using (app.has_org_role(org_id, array['owner','manager','recruiter']::org_role[]))
  with check (app.has_org_role(org_id, array['owner','manager','recruiter']::org_role[]));
create policy booking_update_self on bookings for update
  using (professional_id = auth.uid()) with check (professional_id = auth.uid());

-- ---------------------------------------------------------------------------
-- availability
-- ---------------------------------------------------------------------------
create policy avail_select on availability_rules for select
  using (professional_id = auth.uid() or app.can_view_professional(professional_id));
create policy avail_write on availability_rules for all
  using (professional_id = auth.uid()) with check (professional_id = auth.uid());

create policy availexc_select on availability_exceptions for select
  using (professional_id = auth.uid() or app.can_view_professional(professional_id));
create policy availexc_write on availability_exceptions for all
  using (professional_id = auth.uid()) with check (professional_id = auth.uid());

-- ---------------------------------------------------------------------------
-- messaging
-- ---------------------------------------------------------------------------
create policy conv_select on conversations for select
  using (
    exists (select 1 from conversation_members cm where cm.conversation_id = id and cm.user_id = auth.uid())
    or app.is_platform_admin()
  );
create policy conv_insert on conversations for insert
  with check (created_by = auth.uid() and app.is_active_user());
create policy conv_update on conversations for update
  using (exists (select 1 from conversation_members cm where cm.conversation_id = id and cm.user_id = auth.uid()))
  with check (true);

create policy convmem_select on conversation_members for select
  using (
    user_id = auth.uid()
    or exists (select 1 from conversation_members cm where cm.conversation_id = conversation_members.conversation_id and cm.user_id = auth.uid())
    or app.is_platform_admin()
  );
create policy convmem_insert on conversation_members for insert
  with check (
    exists (select 1 from conversations c where c.id = conversation_id and c.created_by = auth.uid())
    or user_id = auth.uid()
  );
create policy convmem_update_self on conversation_members for update
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy msg_select on messages for select
  using (
    exists (select 1 from conversation_members cm where cm.conversation_id = messages.conversation_id and cm.user_id = auth.uid())
    or app.is_platform_admin()
  );
create policy msg_insert on messages for insert
  with check (
    sender_id = auth.uid() and app.is_active_user()
    and exists (select 1 from conversation_members cm where cm.conversation_id = conversation_id and cm.user_id = auth.uid())
  );
create policy msg_update_self on messages for update
  using (sender_id = auth.uid()) with check (sender_id = auth.uid());

create policy msgatt_select on message_attachments for select
  using (
    exists (
      select 1 from messages m
      join conversation_members cm on cm.conversation_id = m.conversation_id
      where m.id = message_id and cm.user_id = auth.uid()
    )
    or app.is_platform_admin()
  );
create policy msgatt_insert on message_attachments for insert
  with check (exists (select 1 from messages m where m.id = message_id and m.sender_id = auth.uid()));

-- ---------------------------------------------------------------------------
-- notifications
-- ---------------------------------------------------------------------------
create policy notif_select on notifications for select using (user_id = auth.uid());
create policy notif_update on notifications for update
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy notifpref_select on notification_preferences for select using (user_id = auth.uid());
create policy notifpref_upsert on notification_preferences for insert with check (user_id = auth.uid());
create policy notifpref_update on notification_preferences for update
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy notifdel_select on notification_deliveries for select
  using (exists (select 1 from notifications n where n.id = notification_id and n.user_id = auth.uid()));

-- ---------------------------------------------------------------------------
-- billing — read only for clients; writes are service-role (webhooks) only.
-- ---------------------------------------------------------------------------
create policy sub_select on subscriptions for select
  using (app.is_org_member(org_id) or app.is_finance_admin());
create policy stripe_events_select on stripe_events for select
  using (app.is_platform_admin() or app.is_finance_admin());

-- ---------------------------------------------------------------------------
-- audit_logs — SELECT only; NO insert/update/delete policy (append-only via function).
-- ---------------------------------------------------------------------------
create policy audit_select on audit_logs for select
  using (app.is_platform_admin() or app.is_compliance_reviewer() or app.is_finance_admin());

-- ---------------------------------------------------------------------------
-- governance
-- ---------------------------------------------------------------------------
create policy deletion_select on deletion_requests for select
  using (user_id = auth.uid() or requested_by = auth.uid() or app.is_platform_admin());
create policy deletion_insert on deletion_requests for insert
  with check (requested_by = auth.uid());
create policy deletion_update_admin on deletion_requests for update
  using (app.is_platform_admin()) with check (app.is_platform_admin());

create policy export_select on data_exports for select
  using (requester_id = auth.uid() or app.is_platform_admin() or app.is_finance_admin());
create policy export_insert on data_exports for insert
  with check (requester_id = auth.uid() and app.is_active_user());

create policy reports_select on reports for select
  using (
    app.is_platform_admin() or app.is_finance_admin()
    or (org_id is not null and app.is_org_member(org_id))
  );

create policy support_select on support_cases for select
  using (opener_id = auth.uid() or assignee_id = auth.uid() or app.is_platform_admin() or app.is_finance_admin());
create policy support_insert on support_cases for insert
  with check (opener_id = auth.uid());
create policy support_update on support_cases for update
  using (assignee_id = auth.uid() or app.is_platform_admin() or app.is_finance_admin())
  with check (true);
