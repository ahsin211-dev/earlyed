# 05 — Row-Level Security Strategy & Policy Matrix

## Principles

1. **Deny by default.** `ENABLE ROW LEVEL SECURITY` + `FORCE ROW LEVEL SECURITY` on every
   user-sensitive table. With no matching policy, access is denied.
2. **Least privilege.** The WeWeb client uses only the `anon`/`authenticated` roles. It
   never uses the service role. Privileged writes are funneled through Edge Functions.
3. **Centralized predicates.** Policy logic calls stable `SECURITY DEFINER` helper
   functions in schema `app` with a pinned `search_path`, so authorization rules are
   defined once and reused.
4. **Separate read vs write.** Policies are split per command (`SELECT`, `INSERT`,
   `UPDATE`, `DELETE`) so a user who may read a row cannot necessarily modify it.
5. **Public exposure is opt-in.** Public profile data is served through a dedicated view/
   policy exposing only whitelisted columns, never the base table.

## Helper functions (schema `app`)

| Function | Returns | Meaning |
|----------|---------|---------|
| `app.current_user_id()` | uuid | `auth.uid()` wrapper |
| `app.is_active_user()` | bool | caller's `profiles.status = 'active'` |
| `app.has_platform_role(role app_role)` | bool | caller holds a platform role |
| `app.is_platform_admin()` | bool | caller is `platform_admin` |
| `app.is_compliance_reviewer()` | bool | reviewer or admin |
| `app.is_finance_admin()` | bool | finance/support or admin |
| `app.is_org_member(org uuid)` | bool | caller is an active member of org |
| `app.has_org_role(org uuid, roles org_role[])` | bool | caller holds one of the org roles |
| `app.can_view_professional(pro uuid)` | bool | own record, an org with a shared booking/application, or reviewer/admin |

All helpers are `STABLE` and `SECURITY DEFINER` with `SET search_path = app, public,
pg_temp` and are marked `LEAKPROOF` where safe, to remain usable inside RLS predicates.

## Policy matrix (representative)

| Table | anon | professional (owner) | org member | reviewer | admin |
|-------|:----:|:--------------------:|:----------:|:--------:|:-----:|
| `profiles` | ❌ | R/U own | R (linked) | R | R/U |
| `professional_profiles` | R (public view only) | R/U/D own | R (if linked & approved) | R | R |
| `credentials` | ❌ | R/W own | ❌ | R (queue) | R |
| `credential_documents` | ❌ | R own (via signed URL) | ❌ | R (audited) | R |
| `verification_reviews` | ❌ | R own credential's | ❌ | R/W | R/W |
| `organizations` | R (public view only) | ❌ | R; U if owner/manager | R | R/U |
| `organization_members` | ❌ | ❌ | R own org | R | R/W |
| `jobs` | R published-public | R published | R/W own org | R | R/U |
| `shifts` | R published-public | R published | R/W own org | R | R |
| `applications` | ❌ | R/W own | R for own org's jobs | ❌ | R |
| `invitations` | ❌ | R/U own (accept/decline) | R/W own org | ❌ | R |
| `bookings` | ❌ | R own | R own org | ❌ | R |
| `availability_rules` | ❌ | R/W own | R (linked) | ❌ | R |
| `conversations` | ❌ | R if member | R if member | ❌ | R (moderation, audited) |
| `messages` | ❌ | R/W if member | R/W if member | ❌ | R (moderation, audited) |
| `notifications` | ❌ | R/U own | R/U own | R/U own | R/U own |
| `subscriptions` | ❌ | ❌ | R own org; U via Edge only | ❌ | R (finance/admin) |
| `stripe_events` | ❌ | ❌ | ❌ | ❌ | R (admin); W service only |
| `audit_logs` | ❌ | ❌ | ❌ | R scoped | R; **no U/D by anyone** |

R = SELECT, U = UPDATE, W = INSERT/UPDATE, D = DELETE. Writes marked "via Edge only" have
**no** client-facing INSERT/UPDATE policy; only the service role (Edge Functions) writes.

## Special cases

- **Audit logs are append-only for everyone.** No `UPDATE`/`DELETE` policy exists; even
  admins cannot alter them. Inserts happen through a `SECURITY DEFINER` function.
- **Suspended accounts.** Privileged policies AND-in `app.is_active_user()`. A suspended
  professional cannot apply, message, or be booked; they retain read of their own basic
  profile only.
- **Deleted accounts.** On deletion, `profiles.status = 'deleted'` and sessions are
  revoked server-side; every privileged policy fails `app.is_active_user()`.
- **Cross-org isolation.** Org-scoped tables always predicate on
  `app.is_org_member(org_id)`; a member of Org A can never read Org B's rows.

## Testing

Automated pgTAP tests in [`../supabase/tests`](../supabase/tests) simulate each persona
(anonymous, professional, org owner, org manager, unauthorized org user, compliance
reviewer, platform admin) and assert **both allowed and denied** outcomes for every table
class above. See [testing strategy](13-testing-strategy.md).
