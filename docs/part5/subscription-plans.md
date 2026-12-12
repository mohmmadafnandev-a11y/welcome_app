# Subscription plans

## Where plans live

`public.plans` is the single source of truth. Each row is a plan the server can
offer and the app renders. The client never invents a plan, price or allowance.

| Column | Meaning |
| --- | --- |
| `id` | lowercase slug (`free`, `starter`, `pro`) |
| `display_name`, `description` | user-facing text |
| `credit_allowance` | monthly credit quantity, or `NULL` when undecided |
| `welcome_credits` | credits granted once on the Free plan |
| `billing_interval` | `none`, `monthly` or `yearly` |
| `features` | ordered list of honest feature statements |
| `entitlements` | machine-readable flags reserved for enforcement |
| `price_cents`, `currency` | `NULL` until a final commercial decision |
| `provider_product_ids` | reserved for a future payment provider |
| `is_active`, `sort_order` | catalogue visibility and order |

## Seeded development plans

The migration seeds three plans. These are **placeholders**, not final commercial
offers.

| Plan | Interval | Monthly allowance | Welcome credits | Price |
| --- | --- | --- | --- | --- |
| Free | none | not applicable | 20 | free |
| Starter | monthly | to be announced | 0 | to be announced |
| Pro | monthly | to be announced | 0 | to be announced |

Rules that follow from this:

- A `NULL` allowance is rendered as “Monthly allowance to be announced”, never
  as zero or as a made-up number.
- A plan without `price_cents` and `currency` renders “Pricing to be announced”.
- The Free plan has no renewal date. Its value is the one-time welcome grant.
- `features` are strings so the copy can change without an app release.

## Plan activation

Part 5 has exactly one activation path: **demo activation**, and only when
`billing_settings.demo_upgrades_enabled` is true.

- The confirmation sheet says “demo”, states that no payment is processed and
  that no card is requested.
- The server re-checks the switch inside `billing_upgrade_demo`; disabling it in
  the database turns every activation attempt into `capability_unavailable`.
- A subscription row is written with `is_demo = true`. No provider reference is
  written because there is no provider.
- Demo activation may grant the plan's configured allowance once per plan per
  calendar month. A `NULL` allowance grants nothing.
- Switching away and back in the same month does not repeat the allocation
  because the ledger idempotency key includes the plan and `YYYY-MM`.

The app labels the whole surface “Demo mode”. It never says “purchase”,
“subscribe”, “checkout” or “payment succeeded”.

## Changing plan configuration

Update the row directly with the service role (SQL editor or a future admin
tool), then refresh the app:

```sql
update public.plans
set credit_allowance = 120,
    price_cents = 900,
    currency = 'usd'
where id = 'starter';
```

No app release is required. Avoid hard-coding the same value in the client.

Before launch:

```sql
update public.billing_settings set demo_upgrades_enabled = false;
```

That makes plan changes unavailable until a real, server-verified payment path
exists.

## What is intentionally missing

- No annual discount, trial or proration logic.
- No auto-renewal job; `plan_renews_at` is informational.
- No downgrade/refund policy for paid plans, because paid plans cannot be
  bought in Part 5.
- No enforced entitlement gating beyond the existing generation limits; the
  `entitlements` map is stored for later use.
