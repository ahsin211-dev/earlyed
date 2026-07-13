# EarlyEd Phase 0 Planning Package

This directory contains the initial production-planning deliverables for the
EarlyEd Technologies childcare and early-education workforce platform.

The current repository was empty except for a README at the start of this work.
No UI implementation, database migration, or Supabase project configuration has
been started. These documents are intended to be reviewed and approved before
building WeWeb pages, PostgreSQL migrations, Edge Functions, or third-party
integrations.

## Source inputs

- User-provided product specification for a multi-role childcare workforce SaaS
  marketplace.
- Uploaded Google Stitch export saved as
  `frontend_end_earlyed_d76c.pdf`. The file is actually an HTML document. It
  defines the desired visual and UX direction: enterprise childcare platform,
  professional portal, organization/executive dashboard, admin console,
  compliance hub, document center, scheduling/booking calendar, secure
  messaging, storage usage, verification queue, trust/safety indicators, and
  warm professional branding.
- Current official/public pricing references checked for WeWeb, Supabase,
  Stripe Billing, Sentry, and PostHog where recurring-cost assumptions are
  mentioned.

## Deliverables

1. [Architecture decision record](adr-0001-weweb-supabase-stripe.md) and
   [architecture recommendation](architecture-recommendation.md)
2. [Platform ownership model](architecture-recommendation.md#platform-ownership-model)
3. [Role and permission matrix](role-permission-matrix.md)
4. [Initial database ERD](database-erd.md)
5. [RLS strategy](security-rls-strategy.md)
6. [Booking conflict strategy](security-rls-strategy.md#booking-conflict-strategy)
7. [Secure document architecture](security-rls-strategy.md#secure-document-architecture)
8. [Stripe architecture](architecture-recommendation.md#stripe-architecture)
9. [Development milestone plan](implementation-roadmap-and-risks.md#development-milestone-plan)
10. [Risk and limitation register](implementation-roadmap-and-risks.md#risk-and-limitation-register)

## Review gate before implementation

Implementation should not begin until EarlyEd approves:

- Which jurisdictions and regulatory regimes apply.
- Final role names and admin separation-of-duties.
- Required credential types and verification rules.
- Subscription plans, feature gates, trial terms, and invoice/tax requirements.
- Document retention and deletion policy.
- Whether WeWeb-hosted deployment or exported/self-hosted frontend is preferred.
- Whether Supabase Pro, Team, or Enterprise is required for compliance,
  support, SSO, and backup retention.

