# 5. RLS Strategy

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Principles

1. **RLS enabled on every user-sensitive table** — no exceptions
2. **Default deny** — no policy = no access
3. **Use `auth.uid()`** — never trust JWT custom claims for roles
4. **Check account status** — suspended/deleted users get no privileged access
5. **Org scoping via membership** — organization data gated by `organization_members`
6. **Security definer functions** — for complex checks, use immutable helper functions
7. **Service role bypasses RLS** — only in Edge Functions, never in WeWeb

## Policy Pattern Library

### Pattern A: Owner-only access

```sql
-- Professional owns their profile data
CREATE POLICY "professionals_select_own"
  ON professional_profiles FOR SELECT
  USING (user_id = auth.uid() AND is_account_active());

CREATE POLICY "professionals_update_own"
  ON professional_profiles FOR UPDATE
  USING (user_id = auth.uid() AND is_account_active())
  WITH CHECK (user_id = auth.uid());
```

### Pattern B: Public read with field filtering

Public professional data is exposed via a **view** or **RPC**, not direct table access:

```sql
-- Table: no anonymous access
-- View: professional_profiles_public exposes only approved fields
CREATE POLICY "public_profiles_via_view"
  ON professional_profiles FOR SELECT
  USING (
    is_account_active()
    AND (
      user_id = auth.uid()
      OR (
        verification_status = 'verified'
        AND EXISTS (
          SELECT 1 FROM professional_profile_visibility v
          WHERE v.professional_id = professional_profiles.id
          AND v.field_name = ANY(ARRAY['bio', 'skills', ...])
        )
      )
      OR is_platform_admin()
    )
  );
```

### Pattern C: Organization member scoping

```sql
CREATE POLICY "org_members_access_org"
  ON organizations FOR SELECT
  USING (
    is_account_active()
    AND (
      id IN (SELECT organization_id FROM organization_members WHERE user_id = auth.uid())
      OR is_platform_admin()
      OR is_finance_admin()
    )
  );
```

### Pattern D: Role-based write

```sql
CREATE POLICY "org_owners_managers_update_jobs"
  ON jobs FOR UPDATE
  USING (
    is_account_active()
    AND has_org_role(organization_id, ARRAY['owner', 'manager', 'scheduler']::org_role[])
  );
```

### Pattern E: Conversation participants

```sql
CREATE POLICY "conversation_members_read_messages"
  ON messages FOR SELECT
  USING (
    is_account_active()
    AND EXISTS (
      SELECT 1 FROM conversation_members cm
      WHERE cm.conversation_id = messages.conversation_id
      AND cm.user_id = auth.uid()
    )
  );
```

### Pattern F: Credential reviewer access

```sql
CREATE POLICY "credential_owner_and_reviewers"
  ON credentials FOR SELECT
  USING (
    is_account_active()
    AND (
      professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
      OR is_compliance_reviewer()
      OR is_platform_admin()
    )
  );
```

### Pattern G: Audit logs (admin append-only for users)

```sql
-- Users: no access
-- Admins: read only
CREATE POLICY "admins_read_audit_logs"
  ON audit_logs FOR SELECT
  USING (is_platform_admin() OR is_finance_admin() OR is_compliance_reviewer());

-- Insert via security definer function only (no direct user INSERT policy)
```

## RLS Policy Matrix

| Table | Anonymous | Professional | Org Member | Org Owner/Mgr | Compliance | Platform Admin | Finance Admin |
|-------|-----------|--------------|------------|---------------|------------|----------------|---------------|
| `profiles` | 🔒 | Own | Own | Own | 🔒 | All | 👁 billing |
| `user_roles` | 🔒 | Own read | Own read | Own read | Own | All | Own |
| `professional_profiles` | 🔒 | Own CRUD | Public fields | Public + search | 👁 verify | All | 🔒 |
| `organizations` | 🔒 | 🔒 | Own org read | Own org CRUD | 👁 | All | 👁 |
| `organization_members` | 🔒 | 🔒 | Own org read | Own org manage | 🔒 | All | 🔒 |
| `credentials` | 🔒 | Own CRUD | 🔒 | 🔒 | Review queue | All | 🔒 |
| `credential_documents` | 🔒 | Own (metadata) | 🔒 | 🔒 | Review | All | 🔒 |
| `jobs` | 🔒 | Published read | Own org | Own org CRUD | 🔒 | All | 🔒 |
| `shifts` | 🔒 | Published read | Own org | Own org CRUD | 🔒 | All | 🔒 |
| `applications` | 🔒 | Own CRUD | Own org read | Own org manage | 🔒 | All | 🔒 |
| `bookings` | 🔒 | Own read | Own org read | Own org manage | 🔒 | All | 👁 |
| `availability_*` | 🔒 | Own CRUD | 👁 authorized | 👁 authorized | 🔒 | All | 🔒 |
| `conversations` | 🔒 | Participant | Participant | Participant | 🔒 | Support | 🔒 |
| `messages` | 🔒 | Participant | Participant | Participant | 🔒 | Support | 🔒 |
| `notifications` | 🔒 | Own | Own | Own | Own | Own | Own |
| `subscriptions` | 🔒 | 🔒 | 🔒 | Own org read | 🔒 | All | All |
| `stripe_events` | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 👁 | 👁 |
| `audit_logs` | 🔒 | 🔒 | 🔒 | 🔒 | 👁 cred | All | 👁 billing |
| `deletion_requests` | 🔒 | Own | Own | Own | 🔒 | Manage | 🔒 |

## Storage RLS (`storage.objects`)

| Bucket | Access |
|--------|--------|
| `credential-documents` | Owner upload; owner + reviewer download via signed URL |
| `profile-images` | Owner upload; public read for approved profiles |
| `message-attachments` | Conversation participants via signed URL |
| `data-exports` | Requesting user only via signed URL |
| `org-logos` | Org members upload; public read |

```sql
CREATE POLICY "credential_docs_owner"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'credential-documents'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );
```

## Account Status Enforcement

All policies include `is_account_active()`:

```sql
CREATE OR REPLACE FUNCTION is_account_active()
RETURNS boolean AS $$
  SELECT EXISTS (
    SELECT 1 FROM profiles
    WHERE id = auth.uid()
    AND account_status = 'active'
    AND deleted_at IS NULL
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;
```

Suspended users retain login but lose marketplace, messaging, and write policies.

## RLS Testing Strategy

Automated tests in `tests/rls/rls_tests.sql` simulate:

| Persona | JWT User | Tests |
|---------|----------|-------|
| Anonymous | None | All tables denied |
| Professional A | `test_prof_a` | Own data only |
| Professional B | `test_prof_b` | Cannot see A's private data |
| Org Owner | `test_org_owner` | Own org full access |
| Org Manager | `test_org_mgr` | Own org limited write |
| Unauthorized org user | `test_org_outsider` | No cross-org access |
| Compliance reviewer | `test_reviewer` | Credential queue only |
| Platform admin | `test_admin` | Broad read; scoped write |
| Suspended user | `test_suspended` | Denied privileged ops |

### Test Execution

```bash
# Uses SET LOCAL role and request.jwt.claim.sub to simulate users
psql "$DATABASE_URL" -f tests/rls/rls_tests.sql
```

Each test:
1. Sets session to test user
2. Attempts SELECT/INSERT/UPDATE/DELETE
3. Asserts `ROWS = 0` or exception for denied
4. Asserts expected rows for allowed

## Performance Considerations

- Index all columns used in policy `USING` clauses
- Prefer `EXISTS` subqueries over joins in policies
- Use `SECURITY DEFINER` helper functions marked `STABLE` for role checks
- Avoid per-row function calls to external services
- Monitor slow queries on policy-heavy tables

## Migration Rollout

1. Create tables without RLS
2. Add helper functions
3. Enable RLS: `ALTER TABLE x ENABLE ROW LEVEL SECURITY`
4. Add policies (default deny once RLS enabled)
5. Run RLS test suite
6. Deploy to staging; run penetration-style API tests

## Known Limitations

- RLS does not prevent **service role** misuse — protect Edge Function code
- Realtime subscriptions respect RLS but can leak event metadata — scope channels tightly
- `SECURITY DEFINER` functions must be audited for injection and privilege escalation
