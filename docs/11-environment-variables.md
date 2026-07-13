# 11 — Environment Variable & Secret Inventory

Secrets are stored per environment. **Client-safe** values may exist in the WeWeb project.
**Server-only** secrets exist ONLY in Supabase Edge Function secrets (`supabase secrets
set`) or an EarlyEd-owned secret manager — never in WeWeb, browser variables, or this repo.
See `.env.example` for the local template.

## Client-safe (WeWeb / browser) — non-secret
| Variable | Purpose |
|----------|---------|
| `SUPABASE_URL` | Project URL |
| `SUPABASE_ANON_KEY` | Anon key (RLS-scoped, safe for browser) |
| `SENTRY_DSN_FRONTEND` | Frontend error monitoring DSN |
| `POSTHOG_KEY` | Analytics project key (client) |
| `POSTHOG_HOST` | Analytics host |
| `STRIPE_PUBLISHABLE_KEY` | Stripe.js publishable key |
| `APP_ENV` | `development` / `staging` / `production` |

## Server-only (Edge Function secrets) — SECRET
| Variable | Purpose |
|----------|---------|
| `SUPABASE_SERVICE_ROLE_KEY` | Privileged DB access inside Edge Functions ONLY |
| `SUPABASE_DB_URL` | Direct DB connection for migrations/jobs |
| `STRIPE_SECRET_KEY` | Stripe API secret |
| `STRIPE_WEBHOOK_SECRET` | Verify webhook signatures |
| `STRIPE_PRICE_*` | Allowlisted price ids per plan/interval |
| `RESEND_API_KEY` (or `POSTMARK_TOKEN` / `SENDGRID_API_KEY`) | Transactional email |
| `EMAIL_FROM` | Verified sender address |
| `TWILIO_ACCOUNT_SID` / `TWILIO_AUTH_TOKEN` / `TWILIO_FROM` | SMS |
| `SENTRY_DSN_BACKEND` | Edge Function error monitoring |
| `STORAGE_SIGNED_URL_TTL` | Signed URL lifetime (seconds) |
| `MALWARE_SCAN_WEBHOOK_SECRET` | Auth for scan callback |
| `IDEMPOTENCY_SALT` | Salt for idempotency key hashing |

## Rules
- Rotating any server-only secret requires no frontend redeploy.
- No secret is ever logged; Edge Functions redact secrets in error output.
- CI runs a secret scanner; commits containing keys are rejected.
- Each environment (dev/staging/prod) has its own distinct values.
