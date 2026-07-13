# Environment Variable Inventory

**EarlyEd Technologies Workforce Platform**  
All secrets must be stored in Supabase project secrets (Edge Functions) or WeWeb public config as indicated.

## WeWeb (Public — Safe to Expose)

| Variable | Example | Required | Notes |
|----------|---------|----------|-------|
| `SUPABASE_URL` | `https://xxx.supabase.co` | Yes | Per environment |
| `SUPABASE_ANON_KEY` | `eyJ...` | Yes | RLS-scoped |
| `POSTHOG_KEY` | `phc_...` | Phase 4 | Analytics |
| `SENTRY_DSN` | `https://...@sentry.io/...` | Phase 4 | Frontend errors |
| `APP_ENV` | `development` / `staging` / `production` | Yes | Environment label |
| `STRIPE_PUBLISHABLE_KEY` | `pk_test_...` | Phase 3 | Checkout redirect only |

## Supabase Edge Function Secrets

| Secret | Required | Used By | Rotation |
|--------|----------|---------|----------|
| `SUPABASE_URL` | Auto | All functions | N/A |
| `SUPABASE_ANON_KEY` | Auto | User-context functions | On key rotation |
| `SUPABASE_SERVICE_ROLE_KEY` | Auto | Privileged functions | On key rotation |
| `STRIPE_SECRET_KEY` | Phase 3 | `create-checkout-session` | Quarterly |
| `STRIPE_WEBHOOK_SECRET` | Phase 3 | `stripe-webhook` | Per webhook endpoint |
| `RESEND_API_KEY` | Phase 3 | `send-notification` | Quarterly |
| `TWILIO_ACCOUNT_SID` | Optional | SMS notifications | Quarterly |
| `TWILIO_AUTH_TOKEN` | Optional | SMS notifications | Quarterly |
| `TWILIO_FROM_NUMBER` | Optional | SMS notifications | N/A |
| `SENTRY_DSN` | Phase 4 | Edge Function errors | N/A |

## GitHub Actions Secrets

| Secret | Purpose |
|--------|---------|
| `SUPABASE_ACCESS_TOKEN` | CLI deploy |
| `SUPABASE_PROJECT_ID_DEV` | Dev deploy target |
| `SUPABASE_PROJECT_ID_STAGING` | Staging deploy |
| `SUPABASE_PROJECT_ID_PROD` | Production deploy |
| `SUPABASE_DB_PASSWORD` | Migration runs |

## Per-Environment Matrix

| Variable | Dev | Staging | Production |
|----------|-----|---------|------------|
| Supabase project | `earlyed-dev` | `earlyed-staging` | `earlyed-prod` |
| Stripe mode | Test | Test | Live |
| Email sending | Inbucket / Resend test | Resend test | Resend live |
| Domain | `localhost` | `staging.earlyed.com` | `app.earlyed.com` |

## Rotation Procedure

1. Generate new key in provider dashboard
2. Add new secret to Supabase (do not remove old yet)
3. Deploy Edge Functions
4. Verify functionality in staging
5. Remove old secret
6. Document rotation in audit log

## Prohibited

- Service role key in WeWeb variables
- Stripe secret in frontend
- Webhook secrets in Git repository
- Production credentials in development environment
