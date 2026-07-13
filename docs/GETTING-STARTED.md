# Getting Started — Running EarlyEd Locally

This guide covers how to run the EarlyEd platform in development. The stack has two runnable parts:

1. **Backend** — Supabase (PostgreSQL, Auth, Storage, Edge Functions) — lives in this repository
2. **Frontend** — WeWeb project — hosted in EarlyEd's WeWeb workspace (not in this repo)

Phase 0 ships the backend foundation and planning docs. WeWeb UI pages are built in Phase 1+ after planning sign-off.

---

## Prerequisites

| Tool | Version | Purpose |
|------|---------|---------|
| [Docker](https://www.docker.com/) | Latest | Local Supabase services |
| [Supabase CLI](https://supabase.com/docs/guides/cli) | v1.200+ | Migrations, functions, local stack |
| [Deno](https://deno.land/) | v2.x | Edge Function development and checks |
| [Node.js](https://nodejs.org/) | 20+ | Optional tooling |
| `psql` | 15+ | Running SQL tests |
| [WeWeb](https://www.weweb.io/) account | — | Frontend (EarlyEd-owned) |

---

## 1. Clone and prepare

```bash
git clone https://github.com/ahsin211-dev/earlyed.git
cd earlyed
```

Copy environment template (for Edge Functions and local tooling):

```bash
cp .env.example .env
```

---

## 2. Start local Supabase

From the repository root:

```bash
supabase start
```

On first run this downloads Docker images and may take a few minutes. When complete, the CLI prints local URLs and keys:

```
API URL:      http://127.0.0.1:54321
GraphQL URL:  http://127.0.0.1:54321/graphql/v1
DB URL:       postgresql://postgres:postgres@127.0.0.1:54322/postgres
Studio URL:   http://127.0.0.1:54323
Inbucket URL: http://127.0.0.1:54324   # local email catcher
anon key:     eyJ...
service_role: eyJ...
```

Save these values — you will need them for WeWeb and Edge Functions.

### Apply database schema and seed data

```bash
supabase db reset
```

This runs all migrations in `supabase/migrations/` and applies `supabase/seed.sql`.

### Verify Supabase Studio

Open **http://127.0.0.1:54323** and confirm tables exist (`profiles`, `organizations`, `bookings`, etc.).

---

## 3. Create local storage buckets

Storage buckets are not defined in migrations yet. Create them in Studio or via SQL:

```sql
-- Run in Supabase Studio SQL editor or psql
INSERT INTO storage.buckets (id, name, public) VALUES
  ('credential-documents', 'credential-documents', false),
  ('profile-images', 'profile-images', true),
  ('message-attachments', 'message-attachments', false),
  ('data-exports', 'data-exports', false),
  ('org-logos', 'org-logos', true)
ON CONFLICT DO NOTHING;
```

---

## 4. Run Edge Functions locally

### Set function secrets

Create `supabase/.env.local` (gitignored) or export variables:

```bash
# supabase/.env.local
SUPABASE_URL=http://127.0.0.1:54321
SUPABASE_ANON_KEY=<anon-key-from-supabase-start>
SUPABASE_SERVICE_ROLE_KEY=<service-role-key-from-supabase-start>
STRIPE_WEBHOOK_SECRET=whsec_test_placeholder
STRIPE_SECRET_KEY=sk_test_placeholder
```

### Serve all functions

```bash
supabase functions serve --env-file supabase/.env.local
```

Functions are available at:

| Function | URL | Method |
|----------|-----|--------|
| `create-booking` | `http://127.0.0.1:54321/functions/v1/create-booking` | POST |
| `upload-credential` | `http://127.0.0.1:54321/functions/v1/upload-credential` | POST |
| `get-signed-document-url` | `http://127.0.0.1:54321/functions/v1/get-signed-document-url` | POST |
| `stripe-webhook` | `http://127.0.0.1:54321/functions/v1/stripe-webhook` | POST |

### Example: test create-booking

First create a test user in Studio (Authentication → Users), then obtain a JWT via Auth API or Studio, and call:

```bash
curl -X POST http://127.0.0.1:54321/functions/v1/create-booking \
  -H "Authorization: Bearer <USER_JWT>" \
  -H "Content-Type: application/json" \
  -d '{
    "shift_id": "<shift-uuid>",
    "professional_id": "<professional-uuid>",
    "idempotency_key": "test-001"
  }'
```

### Stripe webhook (local)

Use [Stripe CLI](https://stripe.com/docs/stripe-cli):

```bash
stripe listen --forward-to http://127.0.0.1:54321/functions/v1/stripe-webhook
```

Copy the webhook signing secret into `supabase/.env.local`.

---

## 5. Run automated tests

```bash
# RLS policy tests
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" \
  -f tests/rls/rls_tests.sql

# Booking conflict tests
psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" \
  -f tests/booking/conflict_tests.sql

# Edge Function compile checks
deno check supabase/functions/create-booking/index.ts
deno check supabase/functions/upload-credential/index.ts
deno check supabase/functions/get-signed-document-url/index.ts
deno check supabase/functions/stripe-webhook/index.ts
```

See [`tests/README.md`](../tests/README.md) for details.

---

## 6. Connect WeWeb (frontend)

The WeWeb project is **not stored in this repository**. It lives in EarlyEd's WeWeb workspace.

### Setup steps

1. Create or open the **EarlyEd Dev** project in WeWeb
2. Add the **Supabase** plugin
3. Configure public variables only:

| WeWeb variable | Value |
|--------------|-------|
| `SUPABASE_URL` | `http://127.0.0.1:54321` (local) or dev project URL |
| `SUPABASE_ANON_KEY` | Anon key from `supabase start` or dev project |

4. **Do not** add `SUPABASE_SERVICE_ROLE_KEY` or Stripe secrets to WeWeb
5. For privileged actions (bookings, uploads, billing), call Edge Functions from WeWeb workflows:

```
POST {SUPABASE_URL}/functions/v1/create-booking
Header: Authorization: Bearer {user_jwt}
```

6. Preview WeWeb app in the builder or publish to a dev subdomain

### WeWeb → Edge Function pattern

```
User action in WeWeb
  → WeWeb workflow collects form data
  → HTTP request to Edge Function (with user JWT)
  → Edge Function validates JWT + permissions
  → Database / Storage operation
  → Response to WeWeb
  → Update UI state
```

---

## 7. Local development URLs

| Service | URL |
|---------|-----|
| Supabase API | http://127.0.0.1:54321 |
| Supabase Studio | http://127.0.0.1:54323 |
| Email (Inbucket) | http://127.0.0.1:54324 |
| Edge Functions | http://127.0.0.1:54321/functions/v1/{name} |
| PostgreSQL | `postgresql://postgres:postgres@127.0.0.1:54322/postgres` |

---

## 8. Deploy to staging / production

### Database migrations

```bash
# Link to remote project (one-time per environment)
supabase link --project-ref <project-ref>

# Push migrations
supabase db push

# Deploy Edge Functions
supabase functions deploy create-booking
supabase functions deploy upload-credential
supabase functions deploy get-signed-document-url
supabase functions deploy stripe-webhook

# Set secrets on remote project
supabase secrets set STRIPE_SECRET_KEY=sk_live_... STRIPE_WEBHOOK_SECRET=whsec_...
```

### WeWeb

1. Point **EarlyEd Staging** / **Production** WeWeb projects at the matching Supabase URL and anon key
2. Publish from WeWeb to the configured domain
3. Configure Stripe webhook endpoint to the production Edge Function URL

See [`docs/phase-0/environment-variables.md`](phase-0/environment-variables.md) for the full secrets inventory.

---

## 9. Stop local services

```bash
supabase stop
```

To reset all local data:

```bash
supabase db reset
```

---

## Troubleshooting

| Issue | Fix |
|-------|-----|
| `supabase start` fails | Ensure Docker is running; try `supabase stop` then `supabase start` |
| Migrations fail on PostGIS | Use Supabase local (includes PostGIS); plain Postgres images need `postgis/postgis` |
| RLS tests fail on profiles FK | Run against Supabase local (includes `auth` schema) |
| Edge Function 401 | Pass valid `Authorization: Bearer <jwt>` header |
| WeWeb cannot reach local Supabase | Use `host.docker.internal` or ngrok if WeWeb cloud preview cannot reach localhost |
| Email not received | Check Inbucket at http://127.0.0.1:54324 |

---

## Next steps

- Read the [Architecture Overview](architecture/README.md)
- Review [Code Structure Guide](CODE-STRUCTURE.md)
- Complete [Phase 0 Review Checklist](phase-0/REVIEW-CHECKLIST.md) before building WeWeb UI
