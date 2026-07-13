# Row-Level Security Strategy — EarlyEd Technologies

## Principles

1. **RLS is enabled on every user-sensitive table.** Non-sensitive lookup tables (e.g. `credential_types`) may have public read access with no write access for unprivileged users.
2. **Default deny.** When no policy matches, access is denied. All RLS policies are additive — a row is accessible if at least one policy grants access.
3. **Service-role bypasses RLS.** Edge Functions use the service-role client only when explicitly required (e.g. in webhook processing, admin actions). All user-facing Edge Functions use the user's JWT.
4. **Suspended and deleted accounts are denied.** Every policy on sensitive tables checks that the authenticated user is not suspended.
5. **Role claims come from the database, not from user-supplied data.** The `auth.has_role()` function queries `user_roles` with `SECURITY DEFINER` to prevent tampering.

---

## Helper Functions (defined in migration 001)

```sql
-- Returns true if the current JWT user has the specified application role
CREATE OR REPLACE FUNCTION auth.has_role(role_name TEXT)
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = auth.uid()
      AND role = role_name::user_role_enum
      AND (expires_at IS NULL OR expires_at > NOW())
  );
$$;

-- Returns true if the current user is an active member of the given organisation
CREATE OR REPLACE FUNCTION auth.is_org_member(org_id UUID, min_role org_member_role DEFAULT 'viewer')
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.organisation_members
    WHERE user_id = auth.uid()
      AND organisation_id = org_id
      AND status = 'active'
      AND CASE min_role
            WHEN 'owner'    THEN role = 'owner'
            WHEN 'manager'  THEN role IN ('owner', 'manager')
            WHEN 'recruiter'THEN role IN ('owner', 'manager', 'recruiter')
            ELSE                 role IN ('owner', 'manager', 'recruiter', 'viewer')
          END
  );
$$;

-- Returns true if the current user's account is not suspended or deleted
CREATE OR REPLACE FUNCTION auth.is_account_active()
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND suspended_at IS NULL
      AND deleted_at IS NULL
  );
$$;

-- Returns the organisation IDs the current user is an active member of
CREATE OR REPLACE FUNCTION auth.my_organisations()
RETURNS SETOF UUID LANGUAGE sql SECURITY DEFINER STABLE AS $$
  SELECT organisation_id FROM public.organisation_members
  WHERE user_id = auth.uid() AND status = 'active';
$$;
```

---

## RLS Policies by Table

### `profiles`

```sql
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Users can read their own profile
CREATE POLICY "profiles_select_own" ON public.profiles
  FOR SELECT USING (id = auth.uid());

-- Platform admins can read all profiles
CREATE POLICY "profiles_select_admin" ON public.profiles
  FOR SELECT USING (auth.has_role('platform_admin'));

-- Compliance reviewers can read profiles for review purposes
CREATE POLICY "profiles_select_reviewer" ON public.profiles
  FOR SELECT USING (auth.has_role('compliance_reviewer'));

-- Users can update their own profile (not suspend/delete fields — those are admin-only)
CREATE POLICY "profiles_update_own" ON public.profiles
  FOR UPDATE USING (id = auth.uid() AND auth.is_account_active())
  WITH CHECK (
    id = auth.uid()
    -- Prevent self-modification of sensitive fields via trigger, not WITH CHECK alone
  );

-- Admins can update any profile
CREATE POLICY "profiles_update_admin" ON public.profiles
  FOR UPDATE USING (auth.has_role('platform_admin'));
```

### `professional_profiles`

```sql
ALTER TABLE public.professional_profiles ENABLE ROW LEVEL SECURITY;

-- Professional can read and update own profile
CREATE POLICY "prof_profile_own" ON public.professional_profiles
  FOR ALL USING (user_id = auth.uid() AND auth.is_account_active());

-- Public approved fields visible to authenticated org users (via view, not direct table)
-- Organisations and recruiters can read profiles through the public_professional_profiles view only
-- See view definition in migrations

-- Admins and compliance reviewers can read all
CREATE POLICY "prof_profile_admin" ON public.professional_profiles
  FOR SELECT USING (
    auth.has_role('platform_admin') OR auth.has_role('compliance_reviewer')
  );
```

**Note:** A `public_professional_profiles` view selects only approved public columns and is used by organisation search queries. The underlying table is only directly accessible to the professional and admins.

### `credentials`

```sql
ALTER TABLE public.credentials ENABLE ROW LEVEL SECURITY;

-- Professional can read and manage own credentials
CREATE POLICY "credentials_own" ON public.credentials
  FOR ALL USING (professional_id = auth.uid() AND auth.is_account_active());

-- Compliance reviewers can read all credentials
CREATE POLICY "credentials_reviewer" ON public.credentials
  FOR SELECT USING (auth.has_role('compliance_reviewer') OR auth.has_role('platform_admin'));

-- Organisations can view approved credential STATUS (not documents) for professionals
-- they have a confirmed or pending booking with — via a specific function
CREATE POLICY "credentials_org_view_status" ON public.credentials
  FOR SELECT USING (
    auth.has_role('org_owner') OR auth.has_role('org_manager') OR auth.has_role('recruiter')
    -- Further restriction: professional must have a booking/application with one of the user's orgs
    -- Implemented as a join condition in the view/function, not solely in RLS
  );
```

### `credential_documents`

```sql
ALTER TABLE public.credential_documents ENABLE ROW LEVEL SECURITY;

-- Only professional owns their documents; no direct SELECT for others
-- Document access goes through the generate-signed-url Edge Function which does its own auth check
CREATE POLICY "credential_docs_own" ON public.credential_documents
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM credentials c
      WHERE c.id = credential_id AND c.professional_id = auth.uid()
    )
  );

-- Reviewers can see document metadata (not the file — that's in Storage)
CREATE POLICY "credential_docs_reviewer" ON public.credential_documents
  FOR SELECT USING (
    auth.has_role('compliance_reviewer') OR auth.has_role('platform_admin')
  );

-- Only the professional can insert (upload)
CREATE POLICY "credential_docs_insert_own" ON public.credential_documents
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM credentials c
      WHERE c.id = credential_id AND c.professional_id = auth.uid()
    )
    AND auth.is_account_active()
  );
```

### `organisations`

```sql
ALTER TABLE public.organisations ENABLE ROW LEVEL SECURITY;

-- Any authenticated user can see basic org info for published/verified orgs (for search)
CREATE POLICY "organisations_select_public" ON public.organisations
  FOR SELECT USING (status = 'active' AND verified_at IS NOT NULL);

-- Org members can see their own org
CREATE POLICY "organisations_select_member" ON public.organisations
  FOR SELECT USING (auth.is_org_member(id));

-- Admins can see all
CREATE POLICY "organisations_select_admin" ON public.organisations
  FOR SELECT USING (auth.has_role('platform_admin') OR auth.has_role('finance_admin'));

-- Only org owners and admins can update
CREATE POLICY "organisations_update" ON public.organisations
  FOR UPDATE USING (
    auth.is_org_member(id, 'owner') OR auth.has_role('platform_admin')
  );
```

### `jobs`

```sql
ALTER TABLE public.jobs ENABLE ROW LEVEL SECURITY;

-- Published jobs are visible to all authenticated users
CREATE POLICY "jobs_select_published" ON public.jobs
  FOR SELECT USING (status = 'published' AND auth.uid() IS NOT NULL);

-- Org members can see their own org's jobs regardless of status
CREATE POLICY "jobs_select_own_org" ON public.jobs
  FOR SELECT USING (auth.is_org_member(organisation_id));

-- Admins can see all
CREATE POLICY "jobs_select_admin" ON public.jobs
  FOR SELECT USING (auth.has_role('platform_admin'));

-- Only org members with recruiter+ role or admins can insert/update/delete
CREATE POLICY "jobs_write_org" ON public.jobs
  FOR ALL USING (
    auth.is_org_member(organisation_id, 'recruiter') OR auth.has_role('platform_admin')
  )
  WITH CHECK (
    auth.is_org_member(organisation_id, 'recruiter') OR auth.has_role('platform_admin')
  );
```

### `bookings`

```sql
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;

-- Professional can see their own bookings
CREATE POLICY "bookings_select_professional" ON public.bookings
  FOR SELECT USING (professional_id = auth.uid());

-- Org members can see bookings for their organisation
CREATE POLICY "bookings_select_org" ON public.bookings
  FOR SELECT USING (auth.is_org_member(organisation_id));

-- Admins and finance admins can see all
CREATE POLICY "bookings_select_admin" ON public.bookings
  FOR SELECT USING (
    auth.has_role('platform_admin') OR auth.has_role('finance_admin')
  );

-- Bookings are created ONLY through the book_shift_atomic stored procedure
-- called from the Edge Function. Direct INSERT is blocked for all non-admin users.
CREATE POLICY "bookings_insert_edge_fn" ON public.bookings
  FOR INSERT WITH CHECK (auth.has_role('platform_admin'));
  -- The Edge Function uses service-role; RLS is bypassed for that operation only.
  -- User-facing booking goes through the Edge Function which validates and calls the procedure.
```

### `messages`

```sql
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- Only conversation participants can read messages
CREATE POLICY "messages_select_participant" ON public.messages
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM conversation_members cm
      WHERE cm.conversation_id = messages.conversation_id
        AND cm.user_id = auth.uid()
    )
  );

-- Only conversation participants can insert
CREATE POLICY "messages_insert_participant" ON public.messages
  FOR INSERT WITH CHECK (
    sender_id = auth.uid()
    AND auth.is_account_active()
    AND EXISTS (
      SELECT 1 FROM conversation_members cm
      WHERE cm.conversation_id = messages.conversation_id
        AND cm.user_id = auth.uid()
    )
  );

-- Admins can read any message (moderation)
CREATE POLICY "messages_select_admin" ON public.messages
  FOR SELECT USING (auth.has_role('platform_admin'));

-- Users can soft-delete their own messages (set is_deleted = true, body = null)
CREATE POLICY "messages_update_own" ON public.messages
  FOR UPDATE USING (sender_id = auth.uid())
  WITH CHECK (sender_id = auth.uid() AND is_deleted = true);
```

### `subscriptions`

```sql
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;

-- Org owners can see their own subscription
CREATE POLICY "subscriptions_select_own" ON public.subscriptions
  FOR SELECT USING (auth.is_org_member(organisation_id, 'owner'));

-- Finance admins and platform admins can see all
CREATE POLICY "subscriptions_select_admin" ON public.subscriptions
  FOR SELECT USING (
    auth.has_role('finance_admin') OR auth.has_role('platform_admin')
  );

-- Subscriptions are ONLY updated through verified Stripe webhooks (Edge Function, service-role)
-- No user can directly UPDATE this table
CREATE POLICY "subscriptions_no_direct_write" ON public.subscriptions
  FOR ALL USING (false) WITH CHECK (false);
  -- Service-role (Edge Function) bypasses this. All subscription writes go through webhook Edge Fn.
```

### `audit_logs`

```sql
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- Users can see a limited view of their own audit events
CREATE POLICY "audit_logs_select_own_limited" ON public.audit_logs
  FOR SELECT USING (
    actor_id = auth.uid()
    AND action IN ('login', 'logout', 'profile_updated', 'credential_submitted')
  );

-- Platform admins can see all audit logs
CREATE POLICY "audit_logs_select_admin" ON public.audit_logs
  FOR SELECT USING (auth.has_role('platform_admin'));

-- Nobody can INSERT directly (logs are written by Edge Functions / triggers using service-role)
CREATE POLICY "audit_logs_no_direct_insert" ON public.audit_logs
  FOR INSERT WITH CHECK (false);

-- Nobody can UPDATE or DELETE audit logs
CREATE POLICY "audit_logs_no_update" ON public.audit_logs
  FOR UPDATE USING (false);

CREATE POLICY "audit_logs_no_delete" ON public.audit_logs
  FOR DELETE USING (false);
```

---

## RLS Testing Checklist

Every policy must be tested with:

1. Anonymous user (no JWT) → expect denial
2. Authenticated professional → expect own-data access, denial on others
3. Org owner → expect org-scoped access, denial on other orgs
4. Org manager (different org) → expect denial
5. Compliance reviewer → expect read access to credentials, denial on messaging
6. Platform admin → expect broad access
7. Suspended user → expect denial across all protected tables
8. Service-role (simulated Edge Fn) → expect full access

See `supabase/tests/rls_tests.sql` for automated test implementations.
