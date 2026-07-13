# Supabase Backend

PostgreSQL database, Row-Level Security, stored procedures, and Edge Functions for the EarlyEd platform.

## Quick commands

```bash
# Start local stack
supabase start

# Apply migrations + seed
supabase db reset

# Create new migration
supabase migration new <description>

# Serve Edge Functions locally
supabase functions serve --env-file supabase/.env.local

# Deploy to linked remote project
supabase db push
supabase functions deploy <name>
```

See [docs/GETTING-STARTED.md](../docs/GETTING-STARTED.md) for full setup instructions.

## Directory layout

```
supabase/
├── config.toml          # Local ports, auth settings, storage limits
├── seed.sql             # Credential types, skills, subscription plans, config
├── migrations/          # Versioned schema (apply in order)
└── functions/           # Deno Edge Functions
```

## Migrations reference

| File | Contents |
|------|----------|
| `00001_extensions_and_types.sql` | PostGIS, btree_gist, all enum types |
| `00002_core_tables.sql` | Profiles, orgs, credentials, audit logs, RLS helpers |
| `00003_booking_and_marketplace.sql` | Jobs, shifts, bookings, availability, search helpers |
| `00004_communication_and_billing.sql` | Messaging, notifications, Stripe tables |
| `00005_rls_policies.sql` | RLS enabled + policies on all sensitive tables |
| `00006_functions_booking_conflict.sql` | `create_booking_secure()` |
| `00007_search_functions.sql` | `search_professionals()`, `search_opportunities()` |

## Edge Functions

| Function | Auth | Purpose |
|----------|------|---------|
| `create-booking` | User JWT + org role | Confirm booking via `create_booking_secure()` |
| `upload-credential` | User JWT (owner) | Validate and store credential document |
| `get-signed-document-url` | User JWT (owner/reviewer) | Issue 5-min signed download URL |
| `stripe-webhook` | Stripe signature | Idempotent subscription sync |

## Local connection details

After `supabase start`:

| Service | URL |
|---------|-----|
| API | http://127.0.0.1:54321 |
| Studio | http://127.0.0.1:54323 |
| Database | `postgresql://postgres:postgres@127.0.0.1:54322/postgres` |

## Secrets (Edge Functions)

Set in `supabase/.env.local` for local dev, or via `supabase secrets set` for remote:

```
SUPABASE_URL
SUPABASE_ANON_KEY
SUPABASE_SERVICE_ROLE_KEY
STRIPE_SECRET_KEY
STRIPE_WEBHOOK_SECRET
```

Full inventory: [docs/phase-0/environment-variables.md](../docs/phase-0/environment-variables.md)

## Tests

```bash
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -f tests/rls/rls_tests.sql
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -f tests/booking/conflict_tests.sql
```

## Further reading

- [Code structure guide](../docs/CODE-STRUCTURE.md)
- [RLS strategy](../docs/phase-0/05-rls-strategy.md)
- [Database ERD](../docs/phase-0/04-database-erd.md)
