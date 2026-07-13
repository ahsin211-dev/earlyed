# Platform Ownership Model

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Principle

EarlyEd Technologies must **own and control** every production account, credential, domain, and source repository. No agency-owned backends, private plugins, or inaccessible infrastructure.

---

## Ownership Matrix

| Asset | Owner | Admin Contact Role | Access Model |
|-------|-------|-------------------|--------------|
| WeWeb project | EarlyEd | Product / Engineering lead | EarlyEd org admin; contractors invited as editors with audit |
| Supabase organization | EarlyEd | Platform admin | EarlyEd billing owner; separate projects per environment |
| GitHub repository | EarlyEd | Engineering lead | EarlyEd org; branch protection on `main` |
| Production domain & DNS | EarlyEd | IT / Operations | EarlyEd registrar; CNAME to WeWeb/Supabase as needed |
| Stripe account | EarlyEd | Finance admin | EarlyEd business entity; devs get restricted API key access |
| Email provider (Resend/Postmark/SG) | EarlyEd | Operations | API keys in Supabase secrets only |
| SMS provider (Twilio) | EarlyEd | Operations | Optional; same secret management |
| Document storage | EarlyEd | Platform admin | Supabase Storage buckets in EarlyEd project (S3 if migrated) |
| Sentry | EarlyEd | Engineering | EarlyEd org; projects per environment |
| PostHog | EarlyEd | Product | EarlyEd org; data retention configured |
| SSL/TLS certificates | EarlyEd (via WeWeb/Supabase) | IT | Managed by hosting platforms |
| Backup & recovery | EarlyEd | Platform admin | Supabase PITR; documented restore ownership |

---

## Credential Management

### Classification

| Tier | Examples | Storage |
|------|----------|---------|
| Public | Supabase anon key, PostHog project key, Sentry DSN (frontend) | WeWeb env vars |
| Server-only | Service role key, Stripe secret, webhook secrets, email API keys | Supabase Edge Function secrets |
| User secrets | Passwords, MFA seeds | Supabase Auth only |

### Rules

1. **Never** embed service-role key in WeWeb
2. Rotate secrets on staff offboarding and quarterly schedule
3. Maintain [Environment Variable Inventory](../environment-variables.md) with owner and rotation date
4. Use separate Stripe webhook secrets per environment
5. CI/CD uses GitHub OIDC or scoped deploy tokens — not personal PATs in production

---

## Contractor & Agency Access

| Access Type | Allowed | Conditions |
|-------------|---------|------------|
| WeWeb editor | Yes | Time-limited; removed on milestone completion |
| Supabase read-only (staging) | Yes | No production PII without DPA |
| Supabase production | EarlyEd staff only | Break-glass procedure documented |
| Stripe dashboard | Finance + named engineers | No shared logins |
| GitHub write | Via PR only | CODEOWNERS on `supabase/migrations/` |

Deliverables must be pushed to **EarlyEd-owned GitHub** — not agency forks without transfer.

---

## Data Ownership

| Data Class | Owner | Processor |
|------------|-------|-----------|
| User PII | EarlyEd (controller) | Supabase (sub-processor) |
| Credential documents | EarlyEd | Supabase Storage |
| Payment metadata | EarlyEd | Stripe |
| Audit logs | EarlyEd | Supabase |
| Analytics events | EarlyEd | PostHog |

Privacy policy and DPA must list all sub-processors.

---

## Account Provisioning Checklist (EarlyEd Actions)

- [ ] Create WeWeb team workspace under EarlyEd email domain
- [ ] Create Supabase org; projects: `earlyed-dev`, `earlyed-staging`, `earlyed-prod`
- [ ] Create Stripe account; products/prices for org plans
- [ ] Register `earlyed.com` / `app.earlyed.com` DNS
- [ ] Create GitHub org repo `earlyed/platform`
- [ ] Create Sentry org and projects
- [ ] Create PostHog project with AU-friendly settings
- [ ] Select and provision email provider
- [ ] Document all credentials in secure vault (1Password / Bitwarden — EarlyEd owned)

---

## Offboarding & Knowledge Transfer

All documentation in this repository constitutes the knowledge base. Handover requires:

1. Admin access transfer (not duplicate accounts)
2. Updated env inventory
3. Runbook walkthrough: deploy, rollback, backup restore
4. Removal of contractor access within 24 hours of completion

---

## Prohibited Patterns

- Agency-owned Supabase project "for speed"
- WeWeb plugins requiring agency license keys
- Shared Stripe account with other clients
- Undocumented Zapier/Make workflows for critical paths
- Production data in developer personal accounts
