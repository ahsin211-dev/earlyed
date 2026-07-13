# 02 — Platform Ownership Model

EarlyEd Technologies **must own and control** every production account and credential.
No agency-owned accounts, private plugins, or inaccessible backends are used. Agency/
contractor access is granted as a delegated collaborator on EarlyEd-owned accounts and is
revocable at any time.

## Ownership matrix

| Asset | Owner (billing + admin) | How EarlyEd retains control | Contractor access |
|-------|------------------------|-----------------------------|-------------------|
| WeWeb project | EarlyEd | EarlyEd account is workspace owner | Editor invite, revocable |
| Supabase organization + projects (dev/staging/prod) | EarlyEd | EarlyEd owns the org; billing on EarlyEd card | Member role, no owner |
| PostgreSQL database | EarlyEd (inside Supabase) | Direct connection string held by EarlyEd | Scoped role, not `postgres` superuser |
| Stripe account | EarlyEd | EarlyEd is account owner; API keys rotated to EarlyEd | Restricted API key / dashboard role |
| Storage (Supabase Storage / optional AWS S3) | EarlyEd | EarlyEd cloud account | IAM role, least privilege |
| Domain + DNS | EarlyEd | Registrar account in EarlyEd's name | Delegated DNS edit only |
| Source-code repository (this repo) | EarlyEd (GitHub org) | EarlyEd owns the org & repo | Write via team, revocable |
| Monitoring (Sentry) | EarlyEd | EarlyEd org owner | Member |
| Analytics (PostHog) | EarlyEd | EarlyEd org owner | Member |
| Email provider (Resend/Postmark/SendGrid) | EarlyEd | EarlyEd account; DKIM/SPF on EarlyEd domain | API key, revocable |
| SMS provider (Twilio) | EarlyEd | EarlyEd account | API key, revocable |
| All production credentials/secrets | EarlyEd | Stored in Supabase secrets / secret manager owned by EarlyEd | Time-boxed, audited |

## Credential handling rules

1. **Secrets never enter this repo or WeWeb.** They live in Supabase Edge Function
   secrets (per environment) and, where used, a cloud secret manager owned by EarlyEd.
2. **Rotation.** All API keys are rotatable by EarlyEd without contractor involvement.
   A rotation runbook is in [deployment](15-deployment.md).
3. **Offboarding.** Removing a contractor is a single action per platform (revoke
   invite / remove member / rotate any shared key). No shared personal logins.
4. **No proprietary lock-in.** Only standard, documented WeWeb features and open
   components are used. Any proposed plugin requires written EarlyEd approval and must be
   replaceable.

## Handover checklist (knowledge transfer)

- [ ] EarlyEd confirmed as owner on every account in the matrix above.
- [ ] Billing methods are EarlyEd's on every paid service.
- [ ] All secrets present in EarlyEd-owned secret storage; contractor copies destroyed.
- [ ] DNS, DKIM/SPF/DMARC records verified under EarlyEd domain.
- [ ] Repository transferred to / created under EarlyEd GitHub org.
- [ ] Admin user guide + runbooks delivered (see `docs/`).
