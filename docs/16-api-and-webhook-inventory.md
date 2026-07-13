# 16 — API, Edge Function & Webhook Inventory

## Database RPCs (PostgREST, `SECURITY INVOKER` unless noted)
| Function | Args | Returns | Notes |
|----------|------|---------|-------|
| `public.search_jobs(filters jsonb, page int, page_size int)` | filter object, paging | jobs + total count | Server-side filtered, indexed, paginated |
| `public.search_professionals(filters jsonb, page int, page_size int)` | filter object, paging | approved professionals (public-safe fields) + count | Only approved, visibility-respecting |
| `app.accept_booking(...)` | shift, professional, application, idempotency key | booking row / error | `SECURITY DEFINER`; called by Edge Function |
| `app.write_audit_log(...)` | actor, action, resource, before, after | void | `SECURITY DEFINER`; append-only |

## Edge Functions
| Function | Method | Auth | Purpose |
|----------|--------|------|---------|
| `stripe-webhook` | POST | Stripe signature | Verify + idempotent-process billing events |
| `create-checkout-session` | POST | JWT (org owner) | Create Stripe Checkout session (server-chosen price) |
| `create-billing-portal` | POST | JWT (org owner) | Create Billing Portal session |
| `booking-accept` | POST | JWT (org member) | Validate + create booking via `app.accept_booking` |
| `document-signed-url` | POST | JWT | Authz-checked signed upload/download URL |
| `admin-user-action` | POST | JWT (admin) | Suspend/deactivate/role-change with audit |
| `notifications-dispatch` | POST/cron | service | Send email/SMS, log deliveries, retry |

All Edge Functions: verify caller from JWT, re-check authorization server-side, validate
input, act in a transaction, write audit log, return structured errors. Secrets are read
from Edge secrets only.

## Inbound webhooks
| Source | Endpoint | Verification | Idempotency |
|--------|----------|--------------|-------------|
| Stripe | `/functions/v1/stripe-webhook` | `STRIPE_WEBHOOK_SECRET` signature | `stripe_events.stripe_event_id` unique |
| Malware scanner (ready) | `/functions/v1/scan-callback` | `MALWARE_SCAN_WEBHOOK_SECRET` | `credential_documents.scan_status` |

## Third-party service inventory
| Service | Purpose | Secret(s) | Owner |
|---------|---------|-----------|-------|
| Supabase | DB/Auth/Storage/Realtime/Edge | service role, db url | EarlyEd |
| Stripe | Billing | secret key, webhook secret, price ids | EarlyEd |
| Resend/Postmark/SendGrid | Email | api key | EarlyEd |
| Twilio | SMS | sid, token | EarlyEd |
| Sentry | Error monitoring | dsn (frontend client-safe, backend secret) | EarlyEd |
| PostHog | Analytics | project key (client-safe) | EarlyEd |
