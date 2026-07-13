# EarlyEd Test Suite

## Prerequisites

- Supabase local running (`supabase start`) or remote database with migrations applied
- `psql` client

## Running Tests

```bash
# Apply all migrations
supabase db reset

# RLS policy tests (uses transaction rollback — non-destructive)
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -f tests/rls/rls_tests.sql

# Booking conflict tests
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -f tests/booking/conflict_tests.sql
```

## Test Coverage

| Suite | File | Covers |
|-------|------|--------|
| RLS | `rls/rls_tests.sql` | Cross-user access, org isolation, credential privacy, admin access, suspended accounts |
| Booking | `booking/conflict_tests.sql` | Idempotency, shift capacity, overlap exclusion, duplicate applications |

## Notes

- RLS tests simulate `auth.uid()` via `request.jwt.claim.sub`
- Test data uses fixed UUIDs and rolls back in a transaction
- For profiles FK to `auth.users`, run tests against Supabase local (auth schema present)
- Edge Function tests: `deno check supabase/functions/*/index.ts`

## Security Test Scenarios (Manual — Phase 4)

- Direct API access with modified JWT
- Cross-organization data access attempts
- Unauthorized document URL access
- Replayed Stripe webhook events
- Expired signed URL access
- Suspended account session usage
