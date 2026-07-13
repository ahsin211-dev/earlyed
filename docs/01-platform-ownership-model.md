# Platform Ownership Model — EarlyEd Technologies

## Principle

EarlyEd Technologies must own and control every service account, credential, data asset, and platform integration used in production. No agency-owned, third-party-managed, or shared accounts are acceptable for production infrastructure.

---

## Account and Asset Ownership Matrix

| Asset | Owner | Access Level | Notes |
|---|---|---|---|
| WeWeb Project | EarlyEd Technologies | Full owner | Created under EarlyEd's WeWeb account |
| Supabase Organisation | EarlyEd Technologies | Organisation owner | All projects (dev, staging, prod) |
| Supabase Projects (3) | EarlyEd Technologies | Project owner | Development, staging, production |
| PostgreSQL database | EarlyEd Technologies | Full owner via Supabase | Exportable at any time |
| Supabase Storage | EarlyEd Technologies | Full owner | Private buckets; S3-compatible export |
| Stripe Account | EarlyEd Technologies | Account owner | Subscription products, webhooks, payouts |
| Stripe Webhook Secrets | EarlyEd Technologies | Stored in Supabase Secrets | Never in frontend |
| Domain and DNS | EarlyEd Technologies | Registrar owner | Applied to WeWeb custom domain |
| SSL Certificates | EarlyEd Technologies (via CDN/WeWeb) | Auto-managed | Renew alerts configured |
| GitHub Repository | EarlyEd Technologies | Organisation owner | All source code, migrations, tests |
| Resend Account (email) | EarlyEd Technologies | Account owner | API keys in Supabase Secrets |
| Twilio Account (SMS) | EarlyEd Technologies | Account owner | API keys in Supabase Secrets |
| Sentry Organisation | EarlyEd Technologies | Owner | Frontend + Edge Function DSNs |
| PostHog Organisation | EarlyEd Technologies | Owner | Analytics data owned by EarlyEd |
| Production credentials | EarlyEd Technologies | Full control | Rotatable without third-party involvement |

---

## Access During Development

Development team members (contractors, agency staff) are granted **limited, revokable access** to specific projects during active development. They must NOT:

- Hold permanent access to production Supabase projects.
- Have access to production Stripe account credentials.
- Store or retain any production secrets.
- Use personal or agency-owned accounts for any production integration.

Access controls:

- Supabase: invite team members by email with `Developer` role (not Owner).
- GitHub: grant repository access via EarlyEd's GitHub organisation; revoke on offboarding.
- Stripe: use the Stripe Dashboard team-member feature with restricted roles.
- WeWeb: grant collaborator access to EarlyEd's WeWeb project only.

---

## Credential Rotation Policy

| Credential | Rotation Trigger | Owner Action Required |
|---|---|---|
| Supabase JWT secret | Annually or on breach | Rotate in Supabase dashboard; existing sessions invalidated |
| Supabase service-role key | On staff offboarding or breach | Update in Edge Function secrets; redeploy |
| Stripe webhook signing secret | On endpoint change or breach | Regenerate in Stripe; update Supabase Secret |
| Stripe API key | On breach or staff offboarding | Rotate in Stripe dashboard; update Supabase Secret |
| Resend API key | On breach or staff offboarding | Rotate in Resend; update Supabase Secret |
| Twilio Auth token | On breach or staff offboarding | Rotate in Twilio; update Supabase Secret |
| Sentry DSN | On breach | Rotate in Sentry; update WeWeb and Edge Fn config |

---

## Data Residency

By default, Supabase projects are deployed in the AWS region selected at project creation. EarlyEd Technologies should select an Australian region (ap-southeast-2 — Sydney) to align with Australian Privacy Principles and likely data residency expectations for childcare professionals.

- Verify Supabase's current region support before project creation.
- Stripe data is processed and stored in Stripe's infrastructure; Stripe complies with Australian privacy requirements.
- PostHog can be self-hosted on Australian infrastructure if required.
- Resend/Postmark email may route internationally; confirm with provider if data residency is a compliance requirement.

---

## Vendor Lock-in Mitigation

| Component | Lock-in Risk | Mitigation |
|---|---|---|
| WeWeb | High — UI built in WeWeb's builder | Business logic in Supabase/Edge Fns; frontend replaceable |
| Supabase | Medium — hosted Postgres with extensions | Standard PostgreSQL; exportable via pg_dump; can migrate to self-hosted or AWS RDS |
| Stripe | Medium — subscription data in Stripe | Subscription state mirrored in PostgreSQL; can migrate billing provider |
| Supabase Storage | Low — S3-compatible | Migrate to AWS S3 or other S3-compatible provider |
| Resend | Low — standard email API | Replaceable; email logic in Edge Functions |

---

## Knowledge Transfer Requirements

At project completion, EarlyEd Technologies must receive:

1. All service account credentials in a secure password manager (1Password, Bitwarden, or equivalent) owned by EarlyEd.
2. Full GitHub repository access (organisation owner).
3. Documented runbooks for: deployment, backup, restore, credential rotation, environment setup.
4. Admin access to all monitoring dashboards.
5. At least one EarlyEd staff member trained as a Supabase project owner.
6. At least one EarlyEd staff member trained as a WeWeb project owner.
7. Full documentation as specified in the project scope.
