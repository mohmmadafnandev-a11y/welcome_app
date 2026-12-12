# Credit system

## What a credit is

A credit is a server-side unit that pays for generation work. It is not a
currency, has no cash value and cannot be transferred between accounts.

`public.credit_accounts` holds one row per Firebase UID:

| Column | Meaning |
| --- | --- |
| `firebase_uid` | owner, references `profiles` |
| `plan_id` | current plan |
| `balance` | authoritative non-negative balance |
| `plan_started_at` | start of the current plan period |
| `plan_renews_at` | informational renewal date, or `NULL` |
| `welcome_granted_at` | when the one-time welcome grant was applied |

The client only reads this table. Every change is a ledger entry written by an
RPC.

## Costs

`public.billing_settings` is a single row:

| Setting | Default | Meaning |
| --- | --- | --- |
| `generation_credit_cost` | 5 | credits per generated variation |
| `edit_credit_cost` | 5 | credits per thumbnail edit |
| `demo_upgrades_enabled` | true | server switch for demo activation |
| `credit_expiry_days` | `NULL` | reserved; no expiry job in Part 5 |

These are development defaults, not commercial promises. Changing the row
changes the next charge; existing ledger entries are not rewritten.

A request for five variations costs `5 × generation_credit_cost`. The server
charges for the requested quantity, then refunds variations that fail or are
cancelled. A partial job therefore costs only what it delivered.

Example at 5 credits per variation:

| Outcome | Charged | Refunded | Net |
| --- | --- | --- | --- |
| 5 requested, 5 delivered | 25 | 0 | 25 |
| 5 requested, 2 delivered, 3 failed | 25 | 15 | 10 |
| 5 requested, cancelled before any variation | 25 | 25 | 0 |
| Retry 2 failed variations | 10 | depends on outcome | — |

## Sources of credits

| Kind | Source | Notes |
| --- | --- | --- |
| `welcome` | first account provisioning | Free plan, once per UID, key `welcome:<uid>` |
| `plan_allocation` | demo plan activation | only when the plan has a value; once per plan per month |
| `purchase` | future verified purchase | no writer in Part 5 |
| `adjustment` | support/admin | service role only |
| `expiry` | future expiry job | no writer in Part 5 |
| `reversal` | failed job insert or retry rollback | keeps a failed attempt net zero |

Charges and refunds use the `generation_charge` and `generation_refund` kinds.

## Provisioning

A new profile triggers `profiles_provision_billing`, which calls
`billing_ensure_account`:

1. Create the account on the Free plan with balance 0 if missing.
2. Lock the account row.
3. If no `welcome:<uid>` ledger entry exists and the Free plan has welcome
   credits, add them once and stamp `welcome_granted_at`.

The migration also backfills every existing profile with the same idempotent
call. Running the migration twice does not duplicate welcome credits.

## Balance rules

- Balance is always `>= 0` (`check (balance >= 0)`).
- A charge that would go negative raises `insufficient_credits` (HTTP 402) and
  writes nothing.
- A duplicate idempotency key returns the current balance without a new entry.
- Refunds increase the balance; they never create a negative balance.
- The app never adds “optimistic” credits or subtracts locally.

## Spending visibility

`billing_period_usage` aggregates since `plan_started_at`:

- charged credits (positive number),
- refunded credits,
- number of charge entries (generation attempts).

The UI shows net usage as `charged − refunded`. It is derived from the ledger,
not stored as a mutable counter.

## Expiry

The schema carries `expires_at` on grant entries and `credit_expiry_days` on
settings and plans, but Part 5 deliberately does not expire credits. No
background job removes credits, and the UI does not promise expiry.
