# Phase 0 Planning — Review Checklist

Use this checklist when reviewing Phase 0 deliverables before approving Phase 1.

## Architecture & Ownership

- [ ] [Architecture Recommendation](01-architecture-recommendation.md) approved
- [ ] [ADR-001 WeWeb + Supabase](adr-001-weweb-supabase-architecture.md) signed off
- [ ] [Platform Ownership Model](02-platform-ownership-model.md) — EarlyEd accounts provisioned
- [ ] All prohibited patterns understood (no agency backends, no service key in WeWeb)

## Security & Data Model

- [ ] [Role & Permission Matrix](03-role-permission-matrix.md) reviewed by product + compliance
- [ ] [Database ERD](04-database-erd.md) approved
- [ ] [RLS Strategy](05-rls-strategy.md) approved by technical lead
- [ ] [Booking Conflict Strategy](06-booking-conflict-strategy.md) approved
- [ ] [Secure Document Architecture](07-secure-document-architecture.md) approved
- [ ] [Stripe Architecture](08-stripe-architecture.md) approved by finance
- [ ] [Data Retention Matrix](../data-retention-deletion-matrix.md) reviewed by legal

## Delivery & Risk

- [ ] [Development Milestone Plan](09-development-milestone-plan.md) approved
- [ ] [Risk Register](10-risk-and-limitation-register.md) acknowledged
- [ ] Open business rules tracked as GitHub issues
- [ ] Indicative cost estimate acceptable

## Technical PoCs

- [ ] SQL migrations reviewed (`supabase/migrations/`)
- [ ] Booking conflict PoC understood
- [ ] Document access PoC understood
- [ ] Stripe webhook PoC understood (signature verification required before prod)

## UI/UX

- [ ] [Design System](../ui/design-system-from-stitch.md) approved
- [ ] [WeWeb Page Inventory](../ui/weweb-page-inventory.md) approved
- [ ] [Component Inventory](../ui/weweb-component-inventory.md) approved

## Sign-off

| Role | Name | Date | Approved |
|------|------|------|----------|
| Product Owner | | | |
| Technical Lead | | | |
| Compliance | | | |
| Finance | | | |

**Do not begin full WeWeb UI implementation until all required items are checked.**
