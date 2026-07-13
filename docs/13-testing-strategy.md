# 13 — Testing Strategy

## Automated (in this repo)

### SQL / RLS (pgTAP via `supabase test db`)
Located in [`../supabase/tests`](../supabase/tests):

| File | Covers |
|------|--------|
| `000_setup.sql` | Test fixtures & helper to impersonate a user (`set request.jwt.claims`) |
| `010_schema_test.sql` | Tables, key columns, constraints, indexes exist |
| `020_rls_test.sql` | Every persona × table class, allow **and** deny |
| `030_booking_conflicts_test.sql` | Overlap, duplicate, over-fill, idempotency, cancel-reopen |
| `040_stripe_events_test.sql` | Replayed-webhook idempotency, status transitions |
| `050_audit_log_test.sql` | Append-only: no update/delete even by admin |

Personas simulated: anonymous, professional, org owner, org manager, unauthorized org
user, compliance reviewer, platform admin.

### Edge Function tests (Deno)
Located beside each function (`*_test.ts`): signature verification, authz re-checks, input
validation, idempotency, error mapping. Run with `deno test`.

### Constraint & concurrency
Booking exclusion constraint tested with interleaved transactions; unique constraints for
duplicate applications/bookings; check constraints for status transitions.

## Manual (staging checklist)
- WeWeb pages render on desktop/tablet/mobile.
- Auth: register, verify email, reset password, magic link, session expiry, suspended
  account cannot access.
- Role-based journeys per persona (professional, owner, manager, recruiter, reviewer,
  admin, finance).
- File uploads (type/size validation, signed download, scan gate).
- Search & filtering (server-side, pagination, empty/loading states).
- Calendar workflows (day/week/month, time-zone correctness, conflict indicators).
- Messaging (realtime, unread counts, attachments, participant-only access).
- Notifications (in-app/email/SMS prefs, delivery log, retry).
- Admin tools (verification queue, suspend, export, audit view).
- Accessibility (keyboard nav, labels, focus, contrast, non-color status) & cross-browser.

## Security tests (must all fail to breach)
| Attack | Expected result |
|--------|-----------------|
| Direct PostgREST call with anon key for another tenant's rows | Empty / denied by RLS |
| Modified request payload setting `role`/`price`/`status` | Ignored server-side; DB unchanged |
| Cross-organization data access (member of A reads B) | Denied |
| Unauthorized credential document download | 403 from Edge Function; audit entry |
| Duplicate booking / overlapping shift accept | `23P01` / unique violation → rejected |
| Replayed Stripe webhook | No-op via `stripe_events` dedupe |
| Expired signed URL reuse | 403/expired from storage |
| Suspended-account privileged action | Denied by `app.is_active_user()` |
| Attempt to update/delete own audit log | No policy → denied |

## Milestone acceptance
Each phase in [milestone plan](09-milestone-plan.md) has an acceptance checklist; a phase
is "done" only when its automated tests pass in CI and its manual/security checklist is
signed off on staging.
