# Architecture Documentation

Central index for EarlyEd platform architecture. Read these documents before implementing features or WeWeb workflows.

## Quick links

| Document | Description |
|----------|-------------|
| [System overview](#system-overview) | High-level diagram and layer responsibilities |
| [01 Architecture recommendation](../phase-0/01-architecture-recommendation.md) | Full architecture decision and data flows |
| [ADR-001: WeWeb + Supabase](../phase-0/adr/001-weweb-supabase-architecture.md) | Architecture decision record |
| [02 Platform ownership](../phase-0/02-platform-ownership-model.md) | Account ownership and credential management |
| [03 Role & permission matrix](../phase-0/03-role-permission-matrix.md) | 7 roles and enforcement layers |
| [04 Database ERD](../phase-0/04-database-erd.md) | Tables, enums, constraints, indexes |
| [05 RLS strategy](../phase-0/05-rls-strategy.md) | Row-Level Security policies |
| [06 Booking conflicts](../phase-0/06-booking-conflict-strategy.md) | Concurrency and conflict prevention |
| [07 Document security](../phase-0/07-secure-document-architecture.md) | Private storage and signed URLs |
| [08 Stripe billing](../phase-0/08-stripe-architecture.md) | Subscriptions and webhooks |
| [09 Milestone plan](../phase-0/09-development-milestone-plan.md) | Phases 0–4 delivery plan |
| [10 Risk register](../phase-0/10-risk-and-limitation-register.md) | Risks, limitations, mitigations |
| [Environment variables](../phase-0/environment-variables.md) | Secrets and config per environment |
| [Deletion matrix](../data-retention/deletion-matrix.md) | Data retention and GDPR workflow |
| [Design system](../design/design-system.md) | UI tokens from Google Stitch |
| [WeWeb page inventory](../design/weweb-page-inventory.md) | Pages and components map |
| [Code structure guide](../CODE-STRUCTURE.md) | Repository layout and conventions |
| [Getting started](../GETTING-STARTED.md) | How to run locally |

---

## System overview

EarlyEd is a **three-tier secure SaaS platform**:

```
┌─────────────────────────────────────────────────────────────┐
│  PRESENTATION — WeWeb                                       │
│  Responsive UI, role-aware nav, forms, data binding         │
│  Uses: anon key + user JWT only                             │
└──────────────────────────┬──────────────────────────────────┘
                           │ HTTPS
┌──────────────────────────▼──────────────────────────────────┐
│  APPLICATION — Supabase Edge Functions (Deno)                 │
│  Bookings, uploads, signed URLs, Stripe webhooks, exports   │
│  Uses: service role (server-side only)                        │
└──────────────────────────┬──────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────┐
│  DATA — PostgreSQL + Storage + Auth                         │
│  RLS, constraints, stored procedures, private buckets         │
└─────────────────────────────────────────────────────────────┘
```

### External services

| Service | Role |
|---------|------|
| Stripe | Organization subscriptions |
| Resend / Postmark / SendGrid | Transactional email |
| Twilio | SMS (optional) |
| Sentry | Error monitoring |
| PostHog | Product analytics |

---

## Security model

Authorization is enforced in this order:

1. **PostgreSQL RLS** — default deny on all sensitive tables
2. **Database constraints** — UNIQUE, CHECK, EXCLUDE (booking overlaps)
3. **Stored procedures** — `create_booking_secure()`, `process_stripe_event()`
4. **Edge Functions** — JWT validation before privileged operations
5. **Storage policies** — private buckets; signed URLs for downloads
6. **WeWeb UI** — display only; never the security boundary

### Non-negotiable rules

- No `service_role` key in WeWeb
- No Stripe webhook processing in WeWeb
- Subscription status from verified webhooks only
- Credential files via signed URLs only (5 min TTL)
- Roles resolved from database, never from client claims

---

## Data flow patterns

### Read data (WeWeb → Supabase)

```
WeWeb data binding → PostgREST → RLS filters rows → JSON response
```

### Write data (simple CRUD)

```
WeWeb form → INSERT/UPDATE → RLS WITH CHECK → success or denied
```

### Privileged action (booking, upload, billing)

```
WeWeb workflow → Edge Function (user JWT)
  → validate permissions
  → stored procedure or service-role operation
  → audit log
  → response
```

### Realtime (messaging, notifications)

```
WeWeb subscribes to channel → Realtime → RLS on underlying table
```

---

## Module map

| Module | Primary tables | Edge Functions | Phase |
|--------|---------------|----------------|-------|
| Auth & accounts | `profiles`, `user_roles`, `consent_records` | — | 1 |
| Professional profiles | `professional_profiles`, `professional_skills` | — | 1 |
| Organizations | `organizations`, `organization_members`, `organization_locations` | — | 1 |
| Credentials | `credentials`, `credential_documents`, `verification_reviews` | `upload-credential`, `get-signed-document-url` | 1 |
| Jobs & shifts | `jobs`, `shifts`, `job_requirements` | — | 2 |
| Applications & bookings | `applications`, `invitations`, `bookings` | `create-booking` | 2 |
| Availability | `availability_rules`, `availability_exceptions` | — | 2 |
| Search | RPCs: `search_professionals`, `search_opportunities` | — | 2 |
| Messaging | `conversations`, `messages`, `message_attachments` | — | 3 |
| Notifications | `notifications`, `notification_preferences` | `send-notification` (Phase 3) | 3 |
| Billing | `subscriptions`, `subscription_plans`, `stripe_events` | `stripe-webhook`, checkout (Phase 3) | 3 |
| Admin & audit | `audit_logs`, `support_cases`, `platform_config` | — | 4 |

---

## Environment topology

```
GitHub (this repo)
  ├── supabase/migrations/  → CI → supabase db push (staging/prod)
  ├── supabase/functions/   → CI → supabase functions deploy
  └── tests/                → CI → psql test suites

WeWeb (separate platform)
  └── EarlyEd Dev / Staging / Production projects
      └── connected via SUPABASE_URL + anon key only
```

All production accounts are owned by **EarlyEd Technologies**. See [Platform ownership model](../phase-0/02-platform-ownership-model.md).

---

## Architecture review checklist

Before merging schema or security changes:

- [ ] RLS policies added/updated for affected tables
- [ ] RLS tests added to `tests/rls/`
- [ ] No secrets in WeWeb-bound configuration
- [ ] Privileged writes go through Edge Function or security definer RPC
- [ ] Audit log entry for sensitive actions
- [ ] Migration is reversible or documented
- [ ] Phase 0 docs updated if architecture changes

---

## Related reading order

For new engineers:

1. [Getting started](../GETTING-STARTED.md) — run locally
2. [Code structure guide](../CODE-STRUCTURE.md) — repo layout
3. [01 Architecture recommendation](../phase-0/01-architecture-recommendation.md)
4. [03 Role & permission matrix](../phase-0/03-role-permission-matrix.md)
5. [04 Database ERD](../phase-0/04-database-erd.md)
6. [05 RLS strategy](../phase-0/05-rls-strategy.md)
7. Module-specific doc for your current task
