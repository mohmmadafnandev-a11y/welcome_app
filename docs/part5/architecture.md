# Part 5 architecture — plans, credits and billing

Part 5 adds a server-owned plan and credit foundation to StillCraft without
adding a payment gateway. The Flutter app can read plans, balances and credit
history, activate a clearly labelled demo plan when the server allows it, and
show a catalogue of credit packs that cannot be purchased yet.

## Trust boundary

```
Flutter app
  │  Firebase ID token (Authorization: Bearer …)
  ▼
Supabase Edge Functions
  ├─ generation-worker   generation, editing, retry and cancel
  └─ billing-worker      summary, plans, history, packs, demo activation
        │  service-role key (server only)
        ▼
Postgres (RLS on, SELECT-only client grants)
  ├─ billing_settings       generation/edit cost, demo switch
  ├─ plans                  catalogue and entitlements
  ├─ credit_accounts        one row per Firebase UID, authoritative balance
  ├─ credit_transactions    append-only ledger with idempotency keys
  ├─ subscriptions          one row per UID, demo flag
  └─ credit_purchases       foundation only, unused in Part 5
```

The client never writes a balance, plan, subscription or ledger row. It has
`SELECT` grants and row-level security policies that limit reads to the signed-in
Firebase UID. All writes go through the two Edge Functions with the service-role
key.

## Edge Functions

### `billing-worker`

Actions (`POST`, JSON body):

| Action | Result |
| --- | --- |
| `summary` | account, current plan, period usage, costs, demo switch |
| `plans` | active plan catalogue plus current plan and balance |
| `history` | newest-first ledger page (`limit` 1–100, `offset`) |
| `packs` | pack catalogue; `purchasesAvailable` is always `false` in Part 5 |
| `upgrade` | demo activation; returns the refreshed summary |

It verifies the Firebase ID token with Google JWKS, requires a verified email,
and maps database errors to safe codes. Demo activation also checks the server
switch inside the RPC, so a stale client cannot enable it.

`billing-worker` needs only `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` and
`FIREBASE_PROJECT_ID`; the AI keys are not required.

### `generation-worker`

Part 5 hooks existing generation actions:

- `startGeneration` charges `variations × generation_credit_cost` before the job
  row is inserted.
- `startEdit` charges `edit_credit_cost` before the job row is inserted.
- `finalizeJob` refunds failed/cancelled variations, or the whole request when
  no variation was ever created.
- `cancelJob` refunds cancelled variations, or the whole request when the job
  had no variation yet.
- `retryJob` recharges only the variations being retried (or the whole request
  when the job never produced a variation).

A job is never charged twice for the same variation and attempt. See
`generation-billing.md` for the exact policy.

## Flutter structure

```
lib/features/billing/
  data/
    billing_failures.dart      safe error mapping
    billing_repository.dart    Edge Function client + unavailable fallback
  domain/
    billing_models.dart        Plan, CreditAccount, CreditTransaction, packs
  application/
    billing_providers.dart     server data providers and actions
  presentation/
    billing_overview_screen.dart
    plans_screen.dart
    plan_details_screen.dart
    credit_history_screen.dart
    purchase_credits_screen.dart
    widgets/billing_widgets.dart
    widgets/demo_upgrade_sheet.dart
```

Routes are `/billing`, `/billing/plans`, `/billing/plans/:planId`,
`/billing/credits` and `/billing/history`. Entry points are the Settings row, the
Profile shortcut and a compact balance chip on Home. The Home chip is hidden
until the server reports a balance, so no number is guessed.

## Data flow

1. Sign-in establishes a Firebase user. The first profile insert triggers
   `billing_ensure_account`, which creates the Free plan account and grants the
   welcome credits once.
2. Screens watch `billingSummaryProvider`, `planCatalogueProvider`,
   `creditHistoryProvider` and `creditPacksProvider`. Each provider waits for the
   auth stream and calls `billing-worker`.
3. Starting or retrying generation invalidates the billing providers, so the
   balance shown on Home and in Settings follows the server after a charge or
   refund.
4. Demo activation calls `upgrade`, which updates the account and subscription
   in one RPC and may grant a configured allowance once per plan per month.

## Deliberate limits in Part 5

- No payment provider, checkout, card fields, fake transaction or Buy button.
- No final prices or monthly allowances are invented. Undecided values live in
  the database as `NULL` and render as “to be announced”.
- Credit expiry is a reserved column; no expiry job runs in Part 5.
- `credit_purchases` and `provider_product_ids` exist for future payment work.
- Demo upgrades are a server-controlled testing facility, not a sale.
