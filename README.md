# EarlyEd

Initial planning repository for the EarlyEd Technologies childcare and
early-education workforce platform.

## Current state

This repository currently contains Phase 0 planning deliverables only. The
architecture package is designed to be reviewed before full implementation of
the WeWeb frontend, Supabase schema, Edge Functions, and operational workflows.

## Planning documents

- [`docs/planning/README.md`](./docs/planning/README.md)
- [`docs/planning/adr-001-platform-architecture.md`](./docs/planning/adr-001-platform-architecture.md)
- [`docs/planning/role-permission-matrix.md`](./docs/planning/role-permission-matrix.md)
- [`docs/planning/initial-erd.md`](./docs/planning/initial-erd.md)
- [`docs/planning/security-workflow-strategies.md`](./docs/planning/security-workflow-strategies.md)
- [`docs/planning/milestones-risks-and-assumptions.md`](./docs/planning/milestones-risks-and-assumptions.md)

## Planned implementation areas after review

- version-controlled Supabase SQL migrations
- RLS policies and SQL tests
- Supabase Edge Functions for privileged workflows
- WeWeb page and component implementation
- Stripe billing integration
- messaging, notifications, and admin tooling
