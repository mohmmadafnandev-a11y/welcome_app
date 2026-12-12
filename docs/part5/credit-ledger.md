# Credit ledger

## Table

`public.credit_transactions` is append-only. Rows are never updated by the app.

| Column | Meaning |
| --- | --- |
| `id` | UUID primary key |
| `firebase_uid` | owner |
| `kind` | `welcome`, `plan_allocation`, `generation_charge`, `generation_refund`, `purchase`, `adjustment`, `expiry`, `reversal` |
| `amount` | signed; negative for charges, positive for grants/refunds |
| `balance_after` | balance after applying the entry |
| `description` | safe user-facing text |
| `reference_type`, `reference_id` | e.g. `generation_job` / job UUID, `generation_output` / output UUID |
| `idempotency_key` | unique per `(firebase_uid, idempotency_key)` |
| `expires_at` | reserved for grant expiry |
| `created_at` | server timestamp |

Indexes support `(firebase_uid, created_at desc)` for history and
`(reference_type, reference_id)` for auditing a job or variation.

## Atomic write path

All writes call `billing_apply_credit`:

```
billing_apply_credit(uid, amount, kind, key, description, ref_type, ref_id)
  1. Validate amount, kind and key.
  2. Ensure the account exists (and welcome grant is applied once).
  3. SELECT balance FOR UPDATE.               -- serializes concurrent writers
  4. If (uid, key) already exists → return current balance, write nothing.
  5. new_balance = balance + amount.
  6. If new_balance < 0 → raise insufficient_credits, write nothing.
  7. Optionally set expires_at for grant kinds.
  8. UPDATE credit_accounts SET balance = new_balance.
  9. INSERT the ledger row with balance_after = new_balance.
 10. Return new_balance.
```

Because the account row is locked for the duration of the transaction:

- two concurrent charges cannot both spend the same credits;
- an idempotent retry of the same request returns the stored balance instead of
  charging twice;
- `balance_after` is a truthful snapshot at write time.

## Idempotency keys in use

| Key pattern | Written by | Purpose |
| --- | --- | --- |
| `welcome:<uid>` | `billing_ensure_account` | one-time welcome grant |
| `demo-allocation:<uid>:<plan>:<YYYY-MM>` | `billing_upgrade_demo` | one demo allocation per plan per month |
| `job:<jobId>:charge` | `startGeneration` / `startEdit` | initial charge |
| `job:<jobId>:reversal` | job insert failure | undo a charge that never produced a job |
| `job:<jobId>:unstarted-refund:<attempt>` | planning failure, cancel or finalize with no variations | refund the whole request once per billing attempt |
| `retry-job:<jobId>:<attempt>` | retrying a job with no variations | recharge the whole request |
| `retry:<jobId>:<outputId>:<attempt>` | retrying one variation | recharge one variation |
| `refund:<outputId>:<attempt>` | failed/cancelled variation | refund one variation once per attempt |
| `retry-rollback:<jobId>:<outputId>:<attempt>` | partial retry charge failure | make the retry net zero |
| `retry-job-rollback:<jobId>:<attempt>` | job-level retry charge failure | make the retry net zero |

Keys include the attempt where a variation or request can be retried, so a later
attempt can be charged and refunded independently while a repeated delivery of
the same attempt stays idempotent.

## Reading the ledger

`billing-worker` exposes `history` with:

- newest first,
- `limit` clamped to 1–100 (default 30),
- `offset` clamped to `>= 0`,
- rows filtered by the verified UID in the function, not by a client argument.

RLS also allows direct `SELECT` on `credit_transactions` for the owner, so a
future screen could page with Realtime. Part 5 uses the function for a single
consistent view.

## Audit questions the ledger answers

- Why does this account have this balance? Sum of `amount` from zero.
- What did a specific job charge? Filter `reference_type = generation_job` and
  `reference_id = <job>`.
- Was a variation refunded? Filter `reference_type = generation_output`.
- Did a retry double-charge? Each retry has a distinct attempt in the key and a
  matching refund entry when it failed.

## Operational notes

- Never `UPDATE` or `DELETE` ledger rows. Corrections are new `adjustment`
  entries.
- Do not reuse an idempotency key for a different amount or purpose.
- A `reversal` is not a customer refund; it exists to keep a failed attempt from
  changing the balance.
- The service role is the only writer. Client grants are `SELECT` only.
