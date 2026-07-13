# Risk and Limitation Register — EarlyEd Technologies

## Risk Matrix

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| R01 | WeWeb platform instability or pricing change | Medium | High | Core logic in Supabase; frontend is replaceable |
| R02 | Supabase outage | Low | High | Monitor status page; implement retry logic; database exports |
| R03 | Stripe API changes | Low | Medium | Pin Stripe API version; monitor changelog |
| R04 | Data breach via misconfigured RLS | Low | Critical | Automated RLS tests; security review each migration |
| R05 | Service-role key exposed in frontend | Low | Critical | Code review gate; environment variable audit before each deploy |
| R06 | Booking race condition | Low | High | Exclusion constraint + stored procedure (implemented) |
| R07 | Credential document accessed without authorization | Low | Critical | Private storage + Edge Fn signed URL only; audit log |
| R08 | Stripe webhook not verified | Low | Critical | Always verify `Stripe-Signature`; reject invalid |
| R09 | Duplicate Stripe event processed | Medium | Medium | `stripe_events` idempotency table |
| R10 | Australian data residency breach | Medium | High | Select AWS ap-southeast-2 for Supabase; confirm email provider |
| R11 | WWCC or credential document forgery | Medium | High | Compliance reviewer manual verification; document audit trail |
| R12 | Professional double-booked despite constraints | Very Low | High | Exclusion constraint + explicit conflict check + idempotency |
| R13 | Suspended user retains active session | Low | High | RLS checks `suspended_at` on every query; JWT refresh checks status |
| R14 | Mass data deletion by errant admin | Low | Critical | Soft-delete; deletion approval workflow; audit logs; backups |
| R15 | Email deliverability failure | Medium | Medium | Delivery logs; retry logic; fallback provider |
| R16 | Twilio SMS cost overrun | Low | Medium | Feature-flagged; rate limiting; budget alerts |
| R17 | PostGIS not available in chosen Supabase region | Low | Medium | Verify extension availability before Phase 2; fallback to Haversine formula |
| R18 | WeWeb Realtime subscription count limits | Medium | Low | Monitor channel counts; implement pagination for large conversation lists |
| R19 | Storage costs for credential documents | Low | Low | Retention policy; file size limits; lifecycle rules |
| R20 | Full-text search insufficient for complex matching | Low | Medium | Phase 3 can add Typesense/Algolia; architecture supports it |

---

## Platform Limitations

### WeWeb Limitations

| Limitation | Impact | Workaround |
|---|---|---|
| No offline support | Field workers cannot use without internet | Not a target use case; document explicitly |
| WeWeb custom code has limited debugging | Slower frontend development | Use Supabase Edge Functions for complex logic |
| WeWeb Realtime integration requires careful setup | Real-time messaging complexity | Use Supabase Realtime via WeWeb's Supabase plugin |
| WeWeb version control is limited | Difficult to track UI changes | Use WeWeb's built-in version history; major changes noted in CHANGELOG |
| WeWeb free tier limits | Not suitable for production | WeWeb Core/Business plan required |
| No server-side rendering in WeWeb | SEO limitations | Not relevant for authenticated SaaS; login page is static |

### Supabase Limitations

| Limitation | Impact | Workaround |
|---|---|---|
| Free tier connection limits | Not for production | Supabase Pro plan with pgBouncer |
| Edge Functions cold start (~200–500ms) | UX delay on first request | Keep-alive calls for critical functions; cache where possible |
| Realtime channel message size limit (1MB) | Large attachments cannot be sent via Realtime | Attachments use Storage + signed URL |
| Supabase max database size (Pro: 8GB) | May need upgrade for large media | Use S3 for large files; database for metadata only |
| No native cron (Supabase pg_cron requires Pro+) | Scheduled jobs complex | Use pg_cron (Pro+) or external scheduler for reminders |
| PostGIS availability | Required for location search | Confirm extension available on selected plan/region |

### PostgreSQL / RLS Limitations

| Limitation | Impact | Workaround |
|---|---|---|
| Complex RLS policies impact query performance | Slow queries if policies hit unindexed tables | Index all columns used in RLS predicates; benchmark each policy |
| RLS does not apply to service-role | Edge Fn mistakes could bypass RLS | Strict code review; minimal service-role usage |
| `SECURITY DEFINER` functions bypass caller permissions | Risk of privilege escalation | Review all SECURITY DEFINER functions; minimal surface area |

---

## Vendor Lock-in Assessment

| Vendor | Lock-in Level | Migration Path |
|---|---|---|
| WeWeb | High | All business logic in Supabase; replace with Next.js + Supabase SDK (6–12 weeks of frontend rebuild estimated) |
| Supabase | Medium | Standard PostgreSQL; `pg_dump` export; migrate to AWS RDS, Neon, or self-hosted Postgres |
| Stripe | Medium | Subscription data mirrored in PostgreSQL; migrate to Paddle or similar |
| Supabase Storage | Low | S3-compatible; sync to AWS S3 using `rclone` |
| Resend | Very Low | Replace with Postmark, SendGrid, AWS SES; change 1 Edge Function |
| Twilio | Very Low | Replace with Vonage or AWS SNS; change 1 Edge Function |
| PostHog | Very Low | Self-hostable; or replace with Mixpanel, Amplitude |
| Sentry | Very Low | Replace with Rollbar, Bugsnag |

---

## Recurring Cost Estimates

See `11-cost-estimates.md` for detailed cost breakdown.

### Monthly cost range (at expected scale — 500 orgs, 5,000 professionals):

| Service | Estimated Monthly |
|---|---|
| WeWeb | ~$49–$149 USD |
| Supabase | ~$25–$100 USD |
| Stripe (2.9% + $0.30 per transaction, plus subscription fees) | Variable by revenue |
| Resend | ~$20–$50 USD |
| Twilio | ~$50–$200 USD (if SMS enabled) |
| Sentry | ~$0–$26 USD (free or Team plan) |
| PostHog | ~$0–$450 USD (free to scale plan) |
| **Total infrastructure (excl. Stripe fees)** | **~$150–$575 USD/month** |

---

## Unresolved Business Rules (to confirm before Phase 1 build)

| ID | Question | Impact |
|---|---|---|
| B01 | Are professionals charged a fee, or is it free for professionals? | Affects subscription model design |
| B02 | Is there a background check integration (e.g. LEAP, CV Check)? | Affects credential workflow |
| B03 | What is the cancellation penalty policy? | Affects booking stored procedure |
| B04 | Are there mandatory qualifications for posting a job? | Affects job creation validation |
| B05 | What is the data residency requirement (state/country specific)? | Affects Supabase region selection |
| B06 | Is there a dispute resolution workflow beyond status tracking? | Affects support case design |
| B07 | Does the platform take a marketplace commission? | Affects Stripe payment flow (Connect vs. Billing) |
| B08 | What are the legal retention periods for Australian childcare records? | Affects deletion matrix |
| B09 | Is there a requirement for two-factor authentication? | Affects Supabase Auth configuration |
| B10 | What credential types are required vs optional for each role type? | Affects job requirement and matching design |

**These questions must be resolved with EarlyEd Technologies before Phase 1 build commences.**
