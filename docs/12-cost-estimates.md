# Recurring Cost Estimates — EarlyEd Technologies

## Assumptions

These estimates are based on the following scale assumptions for the first 12 months:

| Metric | Conservative | Moderate | Growth |
|---|---|---|---|
| Active organisations | 50 | 200 | 500 |
| Active professionals | 500 | 2,000 | 5,000 |
| Monthly API calls | 500K | 2M | 5M |
| Monthly active bookings | 200 | 1,000 | 3,000 |
| Document storage | 5GB | 20GB | 50GB |
| Monthly email sends | 5,000 | 20,000 | 50,000 |
| Monthly SMS sends | 0 | 2,000 | 5,000 |

**Prices are in USD as of July 2025 and subject to change. Verify with each provider before budgeting.**

---

## Service Cost Breakdown

### WeWeb

| Plan | Monthly Cost | Notes |
|---|---|---|
| Core | ~$49 | Limited custom actions |
| Business | ~$149 | Recommended for production; unlimited workflows |
| Scale | ~$499 | For high-traffic or multi-project needs |

**Recommendation:** Start with Business plan (~$149/month).

### Supabase

| Plan | Monthly Cost | Includes | Notes |
|---|---|---|---|
| Free | $0 | 500MB DB, 1GB storage, 50MB file size limit | Not suitable for production |
| Pro | $25 | 8GB DB, 100GB storage, point-in-time recovery | Sufficient for launch |
| Team | $599 | Advanced features, SSO, priority support | If needed later |

Additional Supabase costs:
- Database compute: ~$0.01–0.0576/hour (shared to dedicated)
- Storage: $0.021/GB beyond included
- Edge Function executions: $2/million (first 2M free)
- Bandwidth: $0.09/GB beyond included

**Recommendation:** Start with Pro plan ($25/month). Expect $50–150/month with usage.

### Stripe

Stripe fees are revenue-based:

| Fee Type | Rate |
|---|---|
| Payment processing | 2.9% + $0.30 per transaction (Australia) |
| Subscription fees | Included in payment processing |
| International cards | Additional 1.5% |

For a subscription platform with $10,000 MRR (monthly recurring revenue):
- Stripe processing: ~$290–450/month (2.9% + fixed fees)

Note: If EarlyEd takes a marketplace commission (not currently specified), Stripe Connect fees apply additionally.

### Resend (Email)

| Tier | Monthly Cost | Emails Included |
|---|---|---|
| Free | $0 | 3,000/month, 100/day |
| Pro | $20 | 50,000/month |
| Business | $90 | 200,000/month |

**Recommendation:** Start with Pro ($20/month).

### Twilio (SMS — Optional)

| Usage | Estimated Cost |
|---|---|
| Per SMS (Australia outbound) | ~$0.075 AUD |
| 2,000 SMS/month | ~$150 AUD (~$100 USD) |
| 5,000 SMS/month | ~$375 AUD (~$250 USD) |

**Recommendation:** Feature-flag SMS; enable only when needed. Budget $100–250 USD/month if enabled.

### Sentry

| Plan | Monthly Cost | Notes |
|---|---|---|
| Free | $0 | 5,000 errors/month |
| Team | $26 | 50,000 errors/month |
| Business | $80 | 1M errors/month |

**Recommendation:** Start with Free; upgrade to Team when approaching limits (~$26/month).

### PostHog

| Plan | Monthly Cost | Notes |
|---|---|---|
| Free | $0 | 1M events/month |
| Paid | Usage-based | $0.0001636/event beyond 1M |

**Recommendation:** Free tier is sufficient for launch.

### Domain and DNS

| Item | Annual Cost |
|---|---|
| Domain registration (.com.au) | ~$20 AUD/year |
| DNS management (Cloudflare) | Free |
| SSL certificate | Free (via WeWeb / Cloudflare) |

---

## Monthly Cost Summary

### Conservative Scale (50 orgs, 500 professionals)

| Service | Monthly Cost (USD) |
|---|---|
| WeWeb Business | $149 |
| Supabase Pro | $50 (estimated with usage) |
| Stripe processing | Variable (revenue-based) |
| Resend | $20 |
| Twilio (disabled) | $0 |
| Sentry | $0 (free tier) |
| PostHog | $0 (free tier) |
| **Total infrastructure** | **~$220/month** |

### Moderate Scale (200 orgs, 2,000 professionals)

| Service | Monthly Cost (USD) |
|---|---|
| WeWeb Business | $149 |
| Supabase Pro | $100 |
| Stripe processing | ~$500 (estimated) |
| Resend | $20 |
| Twilio (enabled) | $100 |
| Sentry Team | $26 |
| PostHog | $0 |
| **Total infrastructure** | **~$395/month (excl. Stripe)** |

### Growth Scale (500 orgs, 5,000 professionals)

| Service | Monthly Cost (USD) |
|---|---|
| WeWeb Scale | $499 |
| Supabase Pro+ | $200–400 |
| Stripe processing | ~$2,000+ (estimated) |
| Resend | $90 |
| Twilio | $250 |
| Sentry Team | $26 |
| PostHog | $50 |
| **Total infrastructure** | **~$1,100–1,300/month (excl. Stripe)** |

---

## Cost Control Recommendations

1. **Start with the Pro plan** on Supabase and scale up only when metrics require it.
2. **Disable SMS** initially; enable as a premium feature when demand is clear.
3. **Monitor Supabase bandwidth** — avoid fetching large datasets unnecessarily.
4. **Use file size limits** (10MB for credentials) to control Storage costs.
5. **Paginate all list queries** — never load full datasets into WeWeb.
6. **Use materialized views** for reporting to avoid expensive real-time aggregates.
7. **Set billing alerts** in Supabase, AWS (if S3 migration), and Stripe.
8. **Review Stripe Radar** fraud prevention to minimise chargeback fees.
