-- 0026 — Private storage buckets + object policies.
-- Guarded so it is a no-op on a plain Postgres (no Supabase `storage` schema) and only
-- executes inside a real Supabase project. All buckets are PRIVATE (public = false);
-- downloads happen only via short-lived signed URLs minted by the document Edge Function.

do $$
begin
  if not exists (select 1 from information_schema.schemata where schema_name = 'storage') then
    raise notice 'storage schema not present; skipping bucket setup (local Postgres)';
    return;
  end if;

  -- Create private buckets (idempotent).
  insert into storage.buckets (id, name, public)
  values
    ('credentials', 'credentials', false),
    ('message-attachments', 'message-attachments', false),
    ('org-logos-private', 'org-logos-private', false),
    ('exports', 'exports', false)
  on conflict (id) do nothing;

  -- Credentials: a user may write/read only objects under their own {user_id}/ prefix.
  -- Reviewers/admins download via the Edge Function (service role), not direct policies.
  drop policy if exists credentials_owner_rw on storage.objects;
  execute $p$
    create policy credentials_owner_rw on storage.objects
      for all to authenticated
      using (bucket_id = 'credentials' and (storage.foldername(name))[1] = auth.uid()::text)
      with check (bucket_id = 'credentials' and (storage.foldername(name))[1] = auth.uid()::text);
  $p$;

  -- Message attachments: readable/writable by conversation members. The {conversation_id}
  -- prefix is validated against membership.
  drop policy if exists msg_attach_member_rw on storage.objects;
  execute $p$
    create policy msg_attach_member_rw on storage.objects
      for all to authenticated
      using (
        bucket_id = 'message-attachments'
        and exists (
          select 1 from public.conversation_members cm
          where cm.conversation_id = ((storage.foldername(name))[1])::uuid
            and cm.user_id = auth.uid()
        )
      )
      with check (
        bucket_id = 'message-attachments'
        and exists (
          select 1 from public.conversation_members cm
          where cm.conversation_id = ((storage.foldername(name))[1])::uuid
            and cm.user_id = auth.uid()
        )
      );
  $p$;

  -- Exports: owner-only prefix.
  drop policy if exists exports_owner_ro on storage.objects;
  execute $p$
    create policy exports_owner_ro on storage.objects
      for select to authenticated
      using (bucket_id = 'exports' and (storage.foldername(name))[1] = auth.uid()::text);
  $p$;
end $$;
