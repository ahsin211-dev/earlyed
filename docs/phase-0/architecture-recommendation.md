# Architecture Recommendation

## Executive recommendation

Build EarlyEd as a backend-owned SaaS marketplace:

- **Frontend:** WeWeb for responsive UI, component reuse, forms, dashboards,
  role-aware navigation, and client workflows.
- **Backend:** Supabase Auth, PostgreSQL, Row-Level Security (RLS), Edge
  Functions, Storage, Realtime, and scheduled jobs.
- **Business rules:** PostgreSQL constraints, RLS policies, stored procedures,
  and Edge Functions. WeWeb may improve UX with conditional visibility, but must
  never be the source of authorization truth.
- **Subscriptions:** Stripe Checkout, Customer Portal, and verified webhook
  synchronization into PostgreSQL.
- **Messaging and notifications:** Supabase Realtime for authorized message and
  notification streams, with transactional email and SMS delivered by
  server-side workers or Edge Functions.
- **Monitoring:** Sentry for frontend and Edge Function errors; PostHog or an
  approved analytics platform for privacy-aware product analytics.
- **Documentation and deployment:** All database migrations, policies, Edge
  Functions, tests, and operating procedures live in GitHub under EarlyEd-owned
  repositories.

This keeps the platform portable: the WeWeb frontend can be replaced later
without rebuilding the credential, booking, billing, audit, and permission
systems.

## Architecture principles

1. **Server-side trust boundary:** Browser clients receive only anon/public
   credentials. Service-role keys, Stripe secrets, document signing secrets, and
   provider tokens remain server-side.
2. **RLS by default:** Every user-sensitive table has RLS enabled before
   production data enters the system.
3. **Least privilege:** Users gain access through explicit roles,
   organization membership, status checks, and purpose-specific reviewer/admin
   assignments.
4. **Auditability:** Sensitive reads and writes emit append-only audit events.
5. **Concurrency safety:** Booking and shift acceptance use transactional
   database functions and constraints, not frontend checks.
6. **Portability:** Core marketplace logic belongs in PostgreSQL functions,
   Edge Functions, and documented APIs rather than WeWeb-only workflows.
7. **Environment separation:** Development, staging, and production use separate
   Supabase projects, Stripe modes/accounts as appropriate, domains, secrets,
   storage buckets, and monitoring environments.

## Recommended system components

| Layer | Recommendation | Responsibility |
| --- | --- | --- |
| Frontend | WeWeb | Responsive UI, reusable components, authenticated Supabase client, public API calls, loading/empty/error states, accessibility |
| Auth | Supabase Auth | Email/password, email verification, password reset, optional magic links, MFA-ready session claims |
| Database | Supabase PostgreSQL | Normalized data model, RLS, constraints, search indexes, transactional booking functions, audit logs |
| Privileged APIs | Supabase Edge Functions | Stripe webhooks, signed document URLs, reviewer actions, admin operations, email/SMS dispatch, rate-limited workflows |
| Storage | Supabase Storage initially; S3-compatible migration path documented | Private credential/message attachments, signed URL issuance, upload validation metadata |
| Realtime | Supabase Realtime | Authorized message threads, in-app notifications, booking/status updates where RLS-safe |
| Billing | Stripe Billing | Checkout, Customer Portal, invoices, trials, subscription lifecycle, payment failures |
| Email | Resend, Postmark, or SendGrid | Transactional verification, credential reminders, booking notifications, admin events |
| SMS | Twilio or approved equivalent | Optional urgent booking and reminder notifications |
| Monitoring | Sentry | Frontend and Edge Function error capture, release tracking |
| Analytics | PostHog or approved equivalent | Product analytics with privacy review, event allowlist, opt-out support |

## WeWeb implementation boundaries

WeWeb should own:

- Landing pages matching the Google Stitch direction.
- Professional onboarding and dashboard.
- Organization dashboard, team management, search, job/shift workflows.
- Admin/compliance dashboards.
- Reusable components: authentication forms, role-aware navigation, dashboard
  shell, profile cards, search filters, credential cards, upload controls,
  status badges, job/shift cards, calendar, booking modal, messaging layout,
  notification dropdown, data tables, pagination, confirmation dialogs, empty
  states, loading skeletons, and error summaries.
- Client-side convenience only: debounced inputs, local form state, optimistic
  pending states, responsive layouts, and accessible interaction patterns.

WeWeb must not own:

- Authorization decisions.
- Role claims or role mutation.
- Subscription status truth.
- Booking conflict prevention.
- Credential verification decisions without server-side validation.
- Private document URL generation.
- Price calculations or Stripe webhook processing.
- Service-role or provider secrets.

## Platform ownership model

EarlyEd Technologies must create, own, and administer:

| Asset | Ownership requirement | Operational notes |
| --- | --- | --- |
| WeWeb workspace/project | EarlyEd-owned workspace | Agency/developer accounts may be invited with least privilege and removed after handover |
| Supabase organization/projects | EarlyEd-owned organization | Separate dev/staging/prod projects; enable backups and log retention appropriate to risk |
| GitHub repository | EarlyEd-owned org/repo | Protected main branch, PR reviews, CI for SQL and Edge Function tests |
| Stripe account | EarlyEd-owned account | Use test mode for non-prod; restrict Dashboard access; enable webhook signing secrets per environment |
| Domain and DNS | EarlyEd-owned registrar/DNS | Separate subdomains for app, staging, API docs, and support as needed |
| Storage | EarlyEd-owned Supabase/S3 account | Private buckets only for credentials and message attachments |
| Email provider | EarlyEd-owned Resend/Postmark/SendGrid | Domain authentication, environment-specific API keys, template versioning |
| SMS provider | EarlyEd-owned Twilio/equivalent | Separate sender configuration and spend controls |
| Sentry | EarlyEd-owned organization | Environment tags, release tags, PII scrubbing |
| Analytics | EarlyEd-owned PostHog/equivalent | Event allowlist, privacy settings, retention settings |
| Secrets | EarlyEd-owned secret stores | No secrets in WeWeb public variables; rotate on staff/vendor offboarding |

## Environments

| Environment | Purpose | Required isolation |
| --- | --- | --- |
| Development | Feature work and local testing | Local Supabase CLI or shared dev project with non-production data only |
| Staging | Release validation and stakeholder review | Separate Supabase project, Stripe test mode, staging email/SMS sandbox, staging domain |
| Production | Live customer data and billing | Separate Supabase project, Stripe live mode, production domain, production monitoring and backups |

Each environment needs its own:

- Supabase URL and anon key.
- Edge Function secrets.
- Stripe webhook signing secret.
- Storage buckets.
- Email/SMS provider keys.
- Sentry DSN and release environment.
- Analytics project key.

## Stripe architecture

Stripe must be treated as the billing source of truth, but PostgreSQL stores the
application's local subscription snapshot for feature gating.

### Data flow

1. Organization owner or billing admin selects a plan in WeWeb.
2. WeWeb calls an authenticated Edge Function to create a Stripe Checkout
   Session. The client passes an organization ID and requested plan ID; the Edge
   Function validates membership and maps the requested plan to server-owned
   Stripe price IDs.
3. Stripe redirects the user to Checkout.
4. Stripe sends lifecycle events to an Edge Function webhook endpoint.
5. The webhook verifies the Stripe signature, stores the `stripe_events` record,
   rejects duplicates, and updates `subscriptions` in a transaction.
6. WeWeb reads feature availability from PostgreSQL views/functions guarded by
   RLS. It never trusts client-submitted subscription status.
7. Customer Portal sessions are created only by Edge Function after validating
   organization billing permissions.

### Required webhook events

- `checkout.session.completed`
- `customer.subscription.created`
- `customer.subscription.updated`
- `customer.subscription.deleted`
- `invoice.payment_succeeded`
- `invoice.payment_failed`
- `customer.updated`
- `payment_method.attached` where needed for support workflows

### Idempotency and audit

- Store every Stripe event ID with processing status and raw payload metadata.
- Use a unique constraint on `stripe_events.stripe_event_id`.
- Process subscription changes in a transaction.
- Log before/after subscription states to `audit_logs`.
- Never delete Stripe event records.

## Recurring cost assumptions

Pricing changes frequently. Treat these as planning assumptions to validate in
the EarlyEd-owned accounts before launch.

| Vendor | Cost drivers | Planning notes |
| --- | --- | --- |
| WeWeb | Seat plan plus hosting plan unless self-hosting exported code | Current public documentation describes separate seat and hosting plans. Code export/self-hosting requires an eligible paid seat. |
| Supabase | Organization plan, per-project compute, database size, storage, egress, log drains, backups, support/compliance tier | Public pricing currently positions Pro for early production and Team/Enterprise for stronger compliance, SSO, support, and retention needs. Run dev/staging/prod as separate projects. |
| Stripe | Standard payment processing, Stripe Billing percentage or subscription plan, disputes, international/currency fees | Billing webhooks and local subscription snapshots are required regardless of pricing tier. |
| Email | Sending volume, dedicated IP/domain options, retention/logging | Pick one provider after deliverability review; avoid sending from personal or agency domains. |
| SMS | Message volume, region, sender registration, compliance fees | Use only for high-value reminders/urgent staffing events until volume is proven. |
| Sentry | Error events, spans, replays, logs, users/features | Enable PII scrubbing and budget limits; sample performance traces and session replays. |
| PostHog | Product analytics events, session replays, feature flags, retention, enterprise controls | Start with a strict event allowlist and billing limits. |
| Storage/bandwidth | Credential files, message attachments, signed URL downloads, backups | Credential documents drive privacy and cost; enforce max file size and retention policies. |

## Open assumptions and unresolved business rules

- Target launch geography and applicable childcare/education regulations are not
  yet confirmed.
- Country-specific identity, work-right, background-check, and
  working-with-children-check providers are not yet selected.
- Whether organizations can directly book professionals without application flow
  needs business approval.
- Subscription plan names, quotas, feature gates, trial rules, cancellation
  policy, and taxes are not yet defined.
- Whether platform admins may view message contents, and under which legal
  basis, needs legal review.
- Document retention durations and deletion exceptions need legal approval.
- AI-assisted verification appears in the Stitch copy; initial production should
  be malware-scanning-ready and automation-ready, but not claim automated
  regulatory verification until integrations and liability are approved.

