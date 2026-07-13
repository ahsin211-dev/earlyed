# Environment Variables Inventory

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## WeWeb (Public / Frontend-Safe)

| Variable | Description | Example | Rotation |
|----------|-------------|---------|----------|
| `SUPABASE_URL` | Project API URL | `https://xxx.supabase.co` | On project migration |
| `SUPABASE_ANON_KEY` | Public anon key | `eyJ...` | Supabase dashboard |
| `STRIPE_PUBLISHABLE_KEY` | Stripe public key | `pk_test_...` | Stripe dashboard |
| `SENTRY_DSN` | Frontend error reporting | `https://...@sentry.io/...` | Sentry project |
| `POSTHOG_KEY` | Analytics project key | `phc_...` | PostHog |
| `APP_ENV` | development / staging / production | `staging` | — |

---

## Supabase Edge Function Secrets (Server-Only)

| Variable | Description | Owner |
|----------|-------------|-------|
| `SUPABASE_SERVICE_ROLE_KEY` | Service role (auto-injected) | Supabase |
| `STRIPE_SECRET_KEY` | Stripe API secret | Finance |
| `STRIPE_WEBHOOK_SECRET` | Webhook signing secret | Finance |
| `EMAIL_API_KEY` | Resend/Postmark/SendGrid | Ops |
| `EMAIL_FROM` | Verified sender address | Ops |
| `TWILIO_ACCOUNT_SID` | SMS (optional) | Ops |
| `TWILIO_AUTH_TOKEN` | SMS (optional) | Ops |
| `TWILIO_FROM_NUMBER` | SMS sender | Ops |
| `SENTRY_DSN` | Edge Function errors | Engineering |

---

## GitHub Actions / CI

| Variable | Description |
|----------|-------------|
| `SUPABASE_ACCESS_TOKEN` | Deploy migrations |
| `SUPABASE_PROJECT_ID` | Target project |
| `SUPABASE_DB_PASSWORD` | CI test database |

---

## Prohibited in WeWeb

- `SUPABASE_SERVICE_ROLE_KEY`
- `STRIPE_SECRET_KEY`
- `STRIPE_WEBHOOK_SECRET`
- Any email/SMS provider secret

---

## Environment Separation

Each environment uses distinct values. Never share production secrets with development.

| Env | Supabase Project | Stripe Mode |
|-----|------------------|-------------|
| development | earlyed-dev | test |
| staging | earlyed-staging | test |
| production | earlyed-prod | live |

---

## Rotation Log Template

| Secret | Last Rotated | Next Due | Rotated By |
|--------|--------------|----------|------------|
| STRIPE_SECRET_KEY | — | — | — |

Maintain in EarlyEd secure vault; not in this repository.
