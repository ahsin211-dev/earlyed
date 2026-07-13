# Testing Strategy

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Automated Tests

| Category | Tool | Location | CI Trigger |
|----------|------|----------|------------|
| RLS policies | pgTAP / SQL scripts | `supabase/tests/rls/` | Every migration PR |
| DB constraints | SQL tests | `supabase/tests/constraints/` | Every migration PR |
| Booking conflicts | SQL tests | `supabase/tests/booking/` | Phase 2+ |
| Edge Functions | Deno test | `supabase/functions/*/test.ts` | Function changes |
| Stripe webhooks | Deno test + fixtures | `supabase/functions/stripe-webhook/` | Phase 3+ |

---

## RLS Test Personas

Simulate JWT contexts for:
- Anonymous
- Professional (active, suspended)
- Organization owner, manager, recruiter
- Unauthorized cross-org user
- Compliance reviewer
- Platform admin (scoped capabilities)
- Finance admin

Each test asserts allowed operations succeed and denied operations fail.

---

## Manual Test Checklists

### Phase 1 — Auth & Profiles
- [ ] Register with weak password rejected
- [ ] Email verification required before protected access
- [ ] Password reset flow
- [ ] Role onboarding redirects correctly
- [ ] Suspended account blocked

### Phase 2 — Marketplace
- [ ] Search pagination and filters
- [ ] Apply to shift; duplicate blocked
- [ ] Booking conflict UI shows server error
- [ ] Calendar timezone display correct

### Phase 3 — Comms & Billing
- [ ] Realtime message delivery
- [ ] Email notification respects preferences
- [ ] Stripe Checkout and webhook sync

### Phase 4 — Admin
- [ ] Credential review queue
- [ ] Data export download
- [ ] Audit log entries for admin actions

### Cross-Cutting
- [ ] Responsive: mobile, tablet, desktop
- [ ] Keyboard navigation and focus states
- [ ] Cross-browser: Chrome, Safari, Firefox, Edge

---

## Security Tests

| Test | Method |
|------|--------|
| Direct API access without JWT | curl → 401/empty |
| Modified role in JWT payload | RLS still denies |
| Cross-org data read | Returns zero rows |
| Unauthorized document URL | 403 |
| Duplicate booking race | Concurrent scripts |
| Replayed Stripe webhook | Second event ignored |
| Expired signed URL | 403 |

---

## Performance Tests (Phase 4)

- Search professionals: p95 < 500ms at 10k profiles
- Confirm booking: p95 < 300ms
- Message list pagination: p95 < 200ms

---

## Milestone Acceptance

Each phase in `09-development-milestone-plan.md` includes an acceptance checklist. Sign-off requires automated tests green + manual checklist completed in staging.
