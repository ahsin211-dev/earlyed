# EarlyEd Technologies Phase 0 Planning Pack

This repository currently contains the initial planning deliverables for the
EarlyEd childcare and early-education workforce platform. The planning package
is architecture-first and intentionally stops short of UI implementation until
the core data, security, and ownership model are reviewed.

## Deliverables in this folder

1. [`adr-001-platform-architecture.md`](./adr-001-platform-architecture.md)
   - Architecture recommendation
   - Platform ownership model
   - Environment strategy
   - Frontend, backend, integrations, observability
   - Initial page and component direction derived from the supplied Stitch export

2. [`role-permission-matrix.md`](./role-permission-matrix.md)
   - Core roles
   - Scope boundaries
   - Capability matrix
   - Enforcement notes for RLS, Edge Functions, and admin controls

3. [`initial-erd.md`](./initial-erd.md)
   - Initial normalized data model
   - Mermaid ERD
   - Table definitions and key constraints
   - Suggested indexes and enum strategy

4. [`security-workflow-strategies.md`](./security-workflow-strategies.md)
   - Row-Level Security strategy
   - Booking conflict prevention approach
   - Secure document architecture
   - Stripe subscription and webhook design
   - Audit logging and data retention guidance

5. [`milestones-risks-and-assumptions.md`](./milestones-risks-and-assumptions.md)
   - Delivery milestone plan
   - Acceptance checklist by phase
   - Risk register
   - Open questions and unresolved business rules
   - Initial recurring cost model and platform limitations

## Phase boundary

The current plan assumes the following sequence:

1. Review and approve Phase 0 deliverables.
2. Implement database schema, constraints, RLS, and test harness.
3. Implement Edge Functions for privileged workflows.
4. Build WeWeb pages and reusable workflows against secured APIs.
5. Add subscriptions, messaging, notifications, admin tooling, and production readiness controls.

## Repository next steps after review

After stakeholder review, the next implementation increment should add:

- `supabase/migrations/` versioned SQL schema and RLS policies
- `supabase/functions/` Edge Functions for privileged flows
- `tests/sql/` RLS and constraint tests
- `docs/` operational runbooks and deployment instructions
