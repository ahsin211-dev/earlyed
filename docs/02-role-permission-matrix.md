# Role and Permission Matrix — EarlyEd Technologies

## Roles

| Role ID | Role Name | Description |
|---|---|---|
| `professional` | Childcare Professional / Educator | Job-seeking individual; manages own profile, credentials, applications |
| `org_owner` | Organisation Owner | Full control of one organisation account and its members |
| `org_manager` | Organisation Manager | Manages jobs, shifts, and bookings within an organisation |
| `recruiter` | Recruiter / Scheduler | Creates and manages job/shift postings; manages candidate pipeline |
| `platform_admin` | Platform Administrator | Full platform oversight; user/org management; no financial override |
| `compliance_reviewer` | Verification / Compliance Reviewer | Reviews and approves credential documents; cannot modify bookings |
| `finance_admin` | Finance / Support Administrator | Subscription and payment oversight; support cases; no credential access |

A user may hold multiple roles (e.g. a user could be both `org_owner` and `platform_admin` in rare cases), but roles are additive and independently validated.

---

## Permission Matrix

Legend: ✅ Full access | 🔒 Own data only | 👁 Read only | ❌ No access | 🔑 Role-gated

### 1. User Accounts and Authentication

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Register / login | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Update own profile | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| View own account | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| View all users | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | 👁 |
| Suspend / reactivate user | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| Delete user account | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| Change user roles | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |

### 2. Professional Profiles

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Create own profile | 🔒 | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| Edit own profile | 🔒 | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| View public profile | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ |
| View private profile fields | 🔒 | ❌ | ❌ | ❌ | ✅ | 👁 | ❌ |
| Search / filter professionals | ❌ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| View verification status | ✅ (own) | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ |
| Override verification status | ❌ | ❌ | ❌ | ❌ | ✅ | ✅ | ❌ |

### 3. Organisations

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Create organisation | ❌ | ✅ (self) | ❌ | ❌ | ✅ | ❌ | ❌ |
| Edit own organisation | ❌ | 🔒 | 🔑 (limited) | ❌ | ✅ | ❌ | ❌ |
| View own organisation | ❌ | 🔒 | 🔒 | 🔒 | ✅ | 👁 | 👁 |
| View all organisations | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | 👁 |
| Suspend organisation | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| Manage team members | ❌ | ✅ | 🔑 (limited) | ❌ | ✅ | ❌ | ❌ |
| View org subscription | ❌ | 🔒 | ❌ | ❌ | ✅ | ❌ | 👁 |

### 4. Credentials and Documents

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Upload own credentials | 🔒 | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| View own credentials | 🔒 | ❌ | ❌ | ❌ | ✅ | ✅ | ❌ |
| View credential status | 🔒 | 🔑 (booked prof.) | 🔑 (booked prof.) | 🔑 (booked prof.) | ✅ | ✅ | ❌ |
| Download credential document | 🔒 | ❌ | ❌ | ❌ | ✅ | ✅ | ❌ |
| Approve / reject credential | ❌ | ❌ | ❌ | ❌ | ✅ | ✅ | ❌ |
| Delete credential document | 🔒 (own, draft) | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |

### 5. Jobs and Shifts

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Create job / shift | ❌ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Edit own org job | ❌ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Publish / pause / cancel job | ❌ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| View published jobs (search) | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| View draft jobs (own org) | ❌ | 🔒 | 🔒 | 🔒 | ✅ | ❌ | ❌ |
| Moderate / remove any job | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |

### 6. Applications and Bookings

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Apply to job / shift | ✅ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| Withdraw own application | 🔒 | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| View own applications | 🔒 | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| View applications to own org jobs | ❌ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Accept / reject application | ❌ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| View own bookings | 🔒 | 🔒 | 🔒 | 🔒 | ✅ | ❌ | 👁 |
| Cancel booking | 🔒 | 🔒 | 🔒 | 🔒 | ✅ | ❌ | ❌ |
| Mark booking complete / no-show | ❌ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| View all bookings | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | 👁 |

### 7. Availability

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Set own availability | ✅ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| View professional availability | 🔒 | 🔑 (approved search) | 🔑 (approved search) | 🔑 (approved search) | ✅ | ❌ | ❌ |

### 8. Messaging

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Send message (participant) | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ | ❌ |
| Read own conversation | 🔒 | 🔒 | 🔒 | 🔒 | 🔑 (oversight) | ❌ | ❌ |
| Moderate / view any conversation | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |

### 9. Notifications

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Manage own notification prefs | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| View own notifications | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Send broadcast notifications | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |

### 10. Subscriptions and Billing

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| Subscribe to plan | ❌ | ✅ | ❌ | ❌ | ✅ | ❌ | ❌ |
| View own subscription | ❌ | 🔒 | ❌ | ❌ | ✅ | ❌ | 👁 |
| Manage billing (Stripe Portal) | ❌ | ✅ | ❌ | ❌ | ✅ | ❌ | ❌ |
| View all subscriptions | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ✅ |
| Override subscription manually | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ✅ |

### 11. Admin and Audit

| Action | Professional | Org Owner | Org Manager | Recruiter | Platform Admin | Compliance Reviewer | Finance Admin |
|---|---|---|---|---|---|---|---|
| View audit logs (own) | 🔒 (limited) | 🔒 (limited) | 🔒 (limited) | 🔒 (limited) | ✅ | ❌ | ❌ |
| View all audit logs | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |
| View admin dashboard | ❌ | ❌ | ❌ | ❌ | ✅ | 🔑 (credential queue) | 🔑 (billing) |
| Export data | ❌ | 🔒 (own org) | ❌ | ❌ | ✅ | ❌ | ✅ |
| Platform configuration | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ | ❌ |

---

## Role Hierarchy Implementation Notes

1. **Roles are stored in `public.user_roles` table**, not in Supabase Auth `user_metadata` (which is user-editable).
2. **JWT claims** are populated from the database via a Supabase Auth hook (`custom_access_token_hook`). The function reads `user_roles` and injects an `app_metadata.roles` array into the JWT.
3. **RLS policies** use `auth.jwt()->'app_metadata'->'roles'` to check role membership. This is evaluated on every query at the database level.
4. **Organisation membership** is separately validated via the `organisation_members` table, not solely via role. A user with role `org_manager` can only act within their assigned organisation(s).
5. **Suspended users** have a `suspended_at` column set. RLS policies check `auth.uid()` against a `suspended_users` view that filters on this field, preventing suspended users from reading or writing protected data regardless of their role.

---

## Database Enforcement Functions

```sql
-- Helper: check if current user has a specific role
CREATE OR REPLACE FUNCTION auth.has_role(role_name TEXT)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = auth.uid()
    AND role = role_name
    AND (expires_at IS NULL OR expires_at > NOW())
  );
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- Helper: check if current user is a member of an organisation
CREATE OR REPLACE FUNCTION auth.is_org_member(org_id UUID)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.organisation_members
    WHERE user_id = auth.uid()
    AND organisation_id = org_id
    AND status = 'active'
  );
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- Helper: check if current user is suspended
CREATE OR REPLACE FUNCTION auth.is_suspended()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
    AND suspended_at IS NOT NULL
  );
$$ LANGUAGE sql SECURITY DEFINER STABLE;
```
