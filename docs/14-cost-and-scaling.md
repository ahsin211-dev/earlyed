# 14 — Cost, Scaling & Portability

Figures are indicative planning ranges (USD/month) for early production scale; confirm
against current vendor pricing. They are **not** timelines.

## Recurring cost estimate (early production)
| Service | Plan assumption | Indicative cost |
|---------|-----------------|-----------------|
| WeWeb | Paid hosting plan | ~$40–$250 depending on tier/traffic |
| Supabase | Pro (per project; dev/staging can share/free) | ~$25–$100+ per project + usage |
| Stripe | Pay-as-you-go | 1.7%–2.9% + fixed per transaction (AU/US vary) |
| Email (Resend/Postmark) | Volume tier | ~$0–$50 at low volume |
| SMS (Twilio) | Per message | ~$0.04–$0.08 per SMS (AU); usage-based |
| Sentry | Team | ~$26+ |
| PostHog | Free tier → usage | $0 to usage-based |
| Storage/bandwidth | Included in Supabase + overage | usage-based |

Cost drivers to monitor: Supabase DB compute & egress, storage volume of documents,
Realtime concurrent connections, SMS volume, Stripe transaction count.

## Platform limitations
- **WeWeb:** no-code runtime; complex logic must live in Postgres/Edge (already the
  design). Watch collection size limits, plugin constraints, and export/portability.
- **Supabase:** connection limits (use Supavisor/pgbouncer pooling), Edge Function
  execution time & memory caps, Realtime concurrent connection quotas, storage object size
  limits, per-plan backup/PITR retention.
- **Stripe:** webhook delivery retries; must be idempotent (handled).

## Vendor lock-in & migration
- **Business logic portability:** schema, RLS, functions, and Edge Functions are all in
  this repo as standard SQL/TypeScript. Postgres is portable to any managed Postgres.
- **Frontend replaceability:** WeWeb talks only to documented Supabase/PostgREST APIs and
  Edge Functions; it can be replaced with a coded frontend without backend changes.
- **Storage:** signed-URL access pattern works with Supabase Storage or AWS S3; the Edge
  Function abstracts the provider.
- **Auth:** Supabase Auth is standard JWT; migration path to another OIDC provider exists
  with user re-mapping.

## Data residency
- Choose a Supabase region matching legal requirements (AU market → AU region *(confirm)*).
- Backups and exports inherit the primary region.
- Document residency in the privacy policy and DPA.

## Data export process
Full personal/org export via `data_exports` + Edge Function (see
[deletion matrix](12-data-retention-deletion-matrix.md)); platform-wide export available to
finance/admin. Exports are standard formats (JSON/CSV) to avoid lock-in.
