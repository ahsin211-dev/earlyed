# EarlyEd Platform Ownership Model

## Ownership policy

EarlyEd Technologies must be the legal and operational owner of all production-critical systems. Implementers may configure resources but must not retain sole-control credentials.

## Control matrix

| Platform area | Required owner | Notes |
|---|---|---|
| WeWeb workspace/project | EarlyEd organization account | At least 2 internal admins; remove vendor lock to external users after handover. |
| Supabase organization/project | EarlyEd | Billing, API keys, service role secrets, backups, and project transferability owned by EarlyEd. |
| PostgreSQL schema + migrations repo | EarlyEd GitHub org/repo | CI/CD and branch protections managed by EarlyEd. |
| Stripe account/products/webhooks | EarlyEd | Webhook secrets rotated by EarlyEd security owner. |
| Storage account (Supabase Storage or AWS S3) | EarlyEd | Private buckets, lifecycle policies, and encryption ownership by EarlyEd. |
| Domain + DNS | EarlyEd registrar account | Includes SPF, DKIM, DMARC, webhook endpoint domains. |
| Email provider (Resend/Postmark/SendGrid) | EarlyEd | Sender identity and suppression management owned internally. |
| SMS provider (Twilio or approved) | EarlyEd | Messaging compliance profile and templates owned internally. |
| Monitoring (Sentry) | EarlyEd | Alert routing, issue visibility, and release tracking controlled by EarlyEd. |
| Analytics (PostHog/approved) | EarlyEd | Data governance and retention under EarlyEd policy. |
| CI/CD + deployment credentials | EarlyEd | No personal/vendor-only deployment keys. |

## Credential governance standard

- Use password manager vault owned by EarlyEd.
- Separate credentials by environment (dev/staging/prod).
- Rotate webhook secrets and API keys on scheduled cadence and after staffing changes.
- Require MFA for production-admin accounts.
- Keep break-glass procedures and incident contacts documented.

## Source-control and change governance

- GitHub repository under EarlyEd org.
- Protected `main` branch, required review checks, signed commits (recommended).
- SQL migrations and Edge Functions are the authoritative deployment artifacts.
- Runbooks for rollback and emergency hotfix are stored in-repo.

## Access model for internal teams

- Product/Admin ops: constrained production admin roles.
- Engineering: least privilege per environment.
- Finance/support: subscription and support datasets only.
- Compliance reviewers: document and verification domains only.

## Third-party dependency approval rules

- No private plugins with undisclosed backend dependencies.
- No agency-owned gateway accounts.
- No client-hosted secrets in frontend variables.
- All integration choices documented with replacement options.

## Handover requirements (before go-live)

1. Ownership transfer checklist complete for all external services.
2. EarlyEd users verified as primary and backup admins.
3. Credential inventory validated against environment variable inventory.
4. DR/backup restore drill performed and documented.
