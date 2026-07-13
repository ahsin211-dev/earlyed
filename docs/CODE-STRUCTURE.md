# Code Structure Guide

How the EarlyEd repository is organized, naming conventions, and where to add new code.

## Repository tree

```
earlyed/
├── README.md                      # Project overview and quick links
├── .env.example                   # Environment variable template
├── .github/
│   └── workflows/
│       └── ci.yml                 # SQL validation, Edge Function checks, docs
│
├── docs/
│   ├── GETTING-STARTED.md         # How to run locally (start here)
│   ├── CODE-STRUCTURE.md          # This file
│   ├── architecture/
│   │   └── README.md              # Architecture documentation index
│   ├── phase-0/                   # Planning deliverables (Phases 0–4 spec)
│   │   ├── 01-architecture-recommendation.md
│   │   ├── 02-platform-ownership-model.md
│   │   ├── 03-role-permission-matrix.md
│   │   ├── 04-database-erd.md
│   │   ├── 05-rls-strategy.md
│   │   ├── 06-booking-conflict-strategy.md
│   │   ├── 07-secure-document-architecture.md
│   │   ├── 08-stripe-architecture.md
│   │   ├── 09-development-milestone-plan.md
│   │   ├── 10-risk-and-limitation-register.md
│   │   ├── REVIEW-CHECKLIST.md
│   │   ├── environment-variables.md
│   │   └── adr/
│   │       └── 001-weweb-supabase-architecture.md
│   ├── design/
│   │   ├── design-system.md       # Colors, typography, components (Stitch)
│   │   └── weweb-page-inventory.md
│   └── data-retention/
│       └── deletion-matrix.md
│
├── supabase/
│   ├── config.toml                # Local Supabase configuration
│   ├── seed.sql                   # Dev seed data (credential types, plans)
│   ├── migrations/                # Ordered SQL migrations (never edit after merge)
│   │   ├── 00001_extensions_and_types.sql
│   │   ├── 00002_core_tables.sql
│   │   ├── 00003_booking_and_marketplace.sql
│   │   ├── 00004_communication_and_billing.sql
│   │   ├── 00005_rls_policies.sql
│   │   ├── 00006_functions_booking_conflict.sql
│   │   └── 00007_search_functions.sql
│   └── functions/                 # Supabase Edge Functions (Deno/TypeScript)
│       ├── create-booking/
│       │   └── index.ts
│       ├── upload-credential/
│       │   └── index.ts
│       ├── get-signed-document-url/
│       │   └── index.ts
│       └── stripe-webhook/
│           └── index.ts
│
└── tests/
    ├── README.md
    ├── rls/
    │   └── rls_tests.sql          # Row-Level Security test scenarios
    └── booking/
        └── conflict_tests.sql     # Booking concurrency tests
```

### What is NOT in this repo

| Asset | Location |
|-------|----------|
| WeWeb project (UI pages, components, workflows) | EarlyEd WeWeb workspace |
| Production secrets | Supabase project secrets dashboard |
| Stripe products/prices | Stripe dashboard (IDs referenced in `seed.sql`) |

---

## Layer responsibilities

| Layer | Path | Responsibility |
|-------|------|----------------|
| **Migrations** | `supabase/migrations/` | Schema, RLS, constraints, stored procedures |
| **Seed** | `supabase/seed.sql` | Lookup data, default config (not user data) |
| **Edge Functions** | `supabase/functions/` | JWT validation, webhooks, signed URLs, orchestration |
| **Tests** | `tests/` | SQL-based RLS and business rule tests |
| **Docs** | `docs/` | Architecture, guides, design, planning |
| **CI** | `.github/workflows/` | Automated validation on PR |

---

## Migration conventions

### File naming

```
NNNNN_short_description.sql
```

Examples: `00008_messaging_rls.sql`, `00009_notification_triggers.sql`

### Migration content order

1. Extensions and types (if new)
2. Tables and indexes
3. Functions and triggers
4. RLS `ENABLE` + policies
5. Grants

### Rules

- **Never modify** a migration that has been merged to `main` — create a new migration instead
- One logical change per migration when possible
- Include `COMMENT ON` for complex functions
- Add rollback notes in migration header comment if non-trivial

### Example header

```sql
-- EarlyEd Platform: <title>
-- Migration: 00008
-- Depends on: 00007
-- Rollback: DROP TABLE IF EXISTS foo CASCADE;
```

---

## Edge Function conventions

### Structure

Each function is a folder with a single `index.ts` entry point:

```
supabase/functions/<function-name>/
  └── index.ts
```

### Standard pattern

```typescript
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

Deno.serve(async (req: Request) => {
  // 1. Handle CORS preflight
  // 2. Validate Authorization header
  // 3. Create supabaseUser client (anon key + user JWT)
  // 4. auth.getUser() — reject if invalid
  // 5. Validate input
  // 6. Check permissions (org membership, role)
  // 7. Create supabaseAdmin client for privileged ops
  // 8. Execute business logic / RPC
  // 9. Write audit log
  // 10. Return JSON response
});
```

### When to use Edge Functions vs SQL

| Use Edge Function | Use SQL (RPC / trigger) |
|-------------------|-------------------------|
| Stripe webhook signature verification | Booking conflict checks |
| File upload validation | RLS enforcement |
| External API calls (email, SMS) | Search queries |
| Signed URL generation | Audit log inserts from triggers |
| Multi-step orchestration | Simple CRUD with RLS |

### Deploy

```bash
supabase functions deploy <function-name>
```

---

## Database naming conventions

| Element | Convention | Example |
|---------|------------|---------|
| Tables | `snake_case`, plural | `organization_members` |
| Columns | `snake_case` | `created_at`, `organization_id` |
| Enums | `snake_case` type | `booking_status` |
| Functions | `snake_case`, verb prefix | `create_booking_secure()` |
| RLS policies | `{table}_{action}_{scope}` | `bookings_select` |
| Indexes | `idx_{table}_{columns}` | `idx_bookings_professional` |
| Foreign keys | `{table}_{column}_fkey` | auto-named by Postgres |

### Standard columns

Most tables include:

```sql
id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
created_at timestamptz NOT NULL DEFAULT now(),
updated_at timestamptz NOT NULL DEFAULT now()  -- where mutable
```

Soft-delete (where used): `deleted_at timestamptz`

---

## RLS helper functions

Defined in `00002_core_tables.sql`. Use these in policies — do not duplicate role logic.

| Function | Purpose |
|----------|---------|
| `is_account_active()` | User not suspended/deleted |
| `has_platform_role(role)` | Check platform role |
| `is_platform_admin()` | Shorthand for admin |
| `is_compliance_reviewer()` | Reviewer or admin |
| `is_finance_admin()` | Finance or admin |
| `is_org_member(org_id)` | Accepted org membership |
| `has_org_role(org_id, roles[])` | Specific org role check |
| `get_professional_id_for_user()` | Resolve professional profile ID |
| `write_audit_log(...)` | Append audit entry |

---

## Test conventions

### Location

| Test type | Path |
|-----------|------|
| RLS scenarios | `tests/rls/<feature>_tests.sql` |
| Business rules | `tests/booking/`, `tests/stripe/`, etc. |

### Pattern

```sql
BEGIN;
  -- setup test data
  SELECT test_set_user('<uuid>');
  SELECT test_assert(<condition>, 'description');
ROLLBACK;
```

Tests must be **non-destructive** (rollback or isolated fixtures).

### Run before PR

```bash
psql "$DATABASE_URL" -f tests/rls/rls_tests.sql
psql "$DATABASE_URL" -f tests/booking/conflict_tests.sql
```

---

## Documentation conventions

| Doc type | Location |
|----------|----------|
| Architecture decisions | `docs/phase-0/adr/` |
| How-to / run guides | `docs/GETTING-STARTED.md` |
| Module architecture | `docs/phase-0/0N-*.md` |
| Design / UI | `docs/design/` |
| Compliance / retention | `docs/data-retention/` |

Update docs when:

- Adding a new Edge Function (document in architecture README module map)
- Changing RLS strategy (update `05-rls-strategy.md`)
- Adding tables (update `04-database-erd.md`)

---

## WeWeb integration points

WeWeb code lives outside this repo. From the backend side, expose:

| Integration | Mechanism |
|-------------|-----------|
| Read/write data | Supabase data bindings (RLS-scoped) |
| Auth | Supabase Auth plugin |
| Search | RPC: `search_professionals`, `search_opportunities` |
| Create booking | Edge Function: `create-booking` |
| Upload credential | Edge Function: `upload-credential` |
| Download document | Edge Function: `get-signed-document-url` |
| Checkout | Edge Function: `create-checkout-session` (Phase 3) |
| Realtime messages | Supabase Realtime subscription |

### WeWeb workflow naming (recommended)

```
auth/login
auth/register
booking/confirm
credential/upload
search/professionals
search/opportunities
billing/checkout
```

---

## Adding a new feature — checklist

1. **Plan** — confirm against role matrix and architecture docs
2. **Migration** — new `0000N_*.sql` with tables, RLS, indexes
3. **Seed** — if lookup data required
4. **Edge Function** — if privileged logic needed
5. **Tests** — RLS tests + business rule tests
6. **Docs** — update ERD, RLS strategy, architecture README module map
7. **WeWeb** — page/workflow in WeWeb project (separate)
8. **CI** — ensure `ci.yml` still passes

---

## CI pipeline

On every PR to `main`:

| Job | Checks |
|-----|--------|
| `sql-validation` | Migration files exist and contain statements |
| `edge-functions` | `deno check` on all `index.ts` files |
| `docs` | All Phase 0 deliverable files present |

Enable `integration-tests` job when a CI Supabase/Postgres service is configured.

---

## Related docs

- [Getting started](GETTING-STARTED.md)
- [Architecture index](architecture/README.md)
- [Environment variables](phase-0/environment-variables.md)
- [Tests README](../tests/README.md)
