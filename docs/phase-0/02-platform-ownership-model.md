# 2. Platform Ownership Model

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Principle

EarlyEd Technologies **must own and control** every production account, credential, domain, and integration. No agency-owned backends, private plugins, or inaccessible infrastructure.

## Ownership Matrix

| Asset | Owner | Managed By | Access Model |
|-------|-------|------------|--------------|
| WeWeb project(s) | EarlyEd Technologies | EarlyEd admin + dev team | EarlyEd org account; dev/staging/prod projects |
| Supabase organization | EarlyEd Technologies | EarlyEd admin + backend engineers | EarlyEd org; separate projects per environment |
| PostgreSQL database | EarlyEd (via Supabase) | Backend engineers | Migrations in GitHub; no direct prod access without audit |
| Supabase Auth | EarlyEd (via Supabase) | Backend engineers | Config per environment |
| Supabase Storage | EarlyEd (via Supabase) | Backend engineers | Private buckets; RLS on `storage.objects` |
| Edge Functions source | EarlyEd (this repo) | Backend engineers | Deployed via Supabase CLI / CI |
| GitHub repository | EarlyEd Technologies | Dev team | `earlyed` org; branch protection on `main` |
| Domain & DNS | EarlyEd Technologies | EarlyEd IT | e.g. `app.earlyed.com`, `api.earlyed.com` |
| Stripe account | EarlyEd Technologies | Finance + engineering | Live/test modes; webhooks to Edge Functions |
| Email provider (Resend/etc.) | EarlyEd Technologies | Engineering | API keys in Supabase secrets |
| SMS provider (Twilio) | EarlyEd Technologies | Engineering | Optional; API keys in Supabase secrets |
| Sentry | EarlyEd Technologies | Engineering | Separate projects per environment |
| PostHog | EarlyEd Technologies | Product + engineering | Self-hosted or cloud under EarlyEd account |
| SSL certificates | EarlyEd (via WeWeb/Supabase) | Automatic | — |
| Backup storage | EarlyEd (via Supabase) | Supabase PITR + exports | Documented in backup plan |

## Credential Management

### Environment Secrets (Supabase Dashboard → Project Settings → Secrets)

| Secret | Environments | Used By |
|--------|--------------|---------|
| `STRIPE_SECRET_KEY` | dev/staging/prod | Edge Functions |
| `STRIPE_WEBHOOK_SECRET` | per env | `stripe-webhook` function |
| `RESEND_API_KEY` | per env | `send-notification` function |
| `TWILIO_*` | per env | SMS notifications (optional) |
| `SENTRY_DSN` | per env | Edge Functions error reporting |

### WeWeb Configuration (Public / Safe)

| Variable | Value | Notes |
|----------|-------|-------|
| `SUPABASE_URL` | Project URL | Public |
| `SUPABASE_ANON_KEY` | Anon key | Public; RLS enforces access |
| `POSTHOG_KEY` | Analytics key | Public write-only key |
| `SENTRY_DSN` | Frontend DSN | Public |

### Never in WeWeb

- `SUPABASE_SERVICE_ROLE_KEY`
- `STRIPE_SECRET_KEY`
- `STRIPE_WEBHOOK_SECRET`
- Email/SMS API keys
- Any key that bypasses RLS

## Deployment Ownership

```mermaid
flowchart LR
    subgraph earlyed [EarlyEd Technologies]
        GH[GitHub Repo]
        SB_DEV[Supabase Dev]
        SB_STG[Supabase Staging]
        SB_PROD[Supabase Production]
        WW[WeWeb Projects]
        STRIPE[Stripe]
    end

    GH -->|CI deploy migrations + functions| SB_DEV
    GH -->|CI deploy migrations + functions| SB_STG
    GH -->|CI deploy migrations + functions| SB_PROD
    WW -->|Anon key only| SB_PROD
    STRIPE -->|Webhooks| SB_PROD
```

### CI/CD (GitHub Actions)

- **On PR:** Run SQL tests, lint Edge Functions
- **On merge to `main`:** Deploy to staging automatically
- **Production deploy:** Manual approval gate; tagged releases

### WeWeb Deployment

- WeWeb publishes to EarlyEd-owned hosting (WeWeb cloud or custom domain)
- WeWeb project linked to correct Supabase project per environment
- No third-party agency publish access without EarlyEd approval

## Knowledge Transfer Requirements

At each phase completion, deliver:

1. Admin credentials handover checklist (all accounts documented)
2. Runbook for deployments, rollbacks, and incident response
3. Architecture and API documentation (this repository)
4. Recorded walkthrough of admin workflows
5. Environment variable inventory with rotation procedure

## Vendor Lock-in Mitigation

| Component | Portability Strategy |
|-----------|---------------------|
| PostgreSQL schema | Standard SQL migrations; exportable via `pg_dump` |
| Business logic | Stored in PostgreSQL functions + Edge Functions (TypeScript) |
| Auth | Supabase Auth uses standard JWT; migratable to custom auth |
| Storage | S3-compatible; export to AWS S3 if needed |
| WeWeb UI | Documented component inventory; backend is frontend-agnostic |
| Stripe | Standard Stripe objects; portable subscription data |

## Account Provisioning Checklist

- [ ] Create EarlyEd Supabase organization
- [ ] Create `earlyed-dev`, `earlyed-staging`, `earlyed-prod` projects
- [ ] Create EarlyEd WeWeb workspace with dev/staging/prod projects
- [ ] Create EarlyEd Stripe account (test + live)
- [ ] Register domain and configure DNS
- [ ] Create Sentry organization and projects
- [ ] Create PostHog project
- [ ] Create email provider account
- [ ] Create GitHub repository with branch protection
- [ ] Document all account owners and billing contacts
- [ ] Enable 2FA on all accounts
- [ ] Store recovery codes in EarlyEd password manager
