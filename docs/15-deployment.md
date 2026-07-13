# 15 — Deployment, Environments & Runbooks

## Environments
| Env | Supabase project | Stripe | Branch | Promotion |
|-----|------------------|--------|--------|-----------|
| Development | `earlyed-dev` | test | feature branches | local `supabase start` mirrors |
| Staging | `earlyed-staging` | test | `main` after review | auto on merge (CI) |
| Production | `earlyed-prod` | live | tagged release | manual approval gate |

## Migration workflow (forward-only)
1. Add a new timestamped file in `supabase/migrations/`. Never edit an applied migration.
2. CI applies migrations to an ephemeral Postgres and runs the test suite.
3. On merge to `main`, CI applies to **staging** (`supabase db push`) and runs tests.
4. Production apply is a **manual, approved** step, preceded by a fresh backup.

### Rollback plan
- Migrations are written to be additive/reversible where feasible; destructive changes ship
  with an explicit down migration and a pre-apply backup.
- If a production migration fails: halt, restore from the pre-apply backup / PITR to the
  timestamp before apply, investigate on staging, re-issue a corrected forward migration.
- Never make destructive production DB changes without a migration + rollback + backup.

## Edge Function deployment
```bash
supabase functions deploy stripe-webhook --project-ref <ref>
supabase secrets set --env-file .env.production   # server-only secrets
```
Register the Stripe webhook endpoint URL per environment and store its
`STRIPE_WEBHOOK_SECRET`.

## Secret rotation runbook
1. Generate new secret in the provider.
2. `supabase secrets set KEY=new` for the environment.
3. Redeploy affected functions (no frontend redeploy needed).
4. Revoke old secret at the provider.
5. Record rotation in the ops log.

## Backup & recovery runbook
- Verify Supabase daily backups + PITR enabled on prod.
- Monthly restore drill into a scratch project; validate schema + row counts + a sample
  RLS test.
- Store restore steps and last-drill date in the ops log.

## Monitoring & alerting
- Sentry: frontend + Edge Function error alerts routed to on-call.
- PostHog: product funnels; alert on auth/booking/checkout error-rate spikes.
- Supabase: DB CPU/connections/disk alerts; Edge Function error-rate alerts.

## Local development
```bash
supabase start            # Postgres + Auth + Storage + Edge runtime
supabase db reset         # apply migrations + seed
supabase test db          # pgTAP tests
supabase functions serve  # run Edge Functions locally
```
