# Generation billing policy

Part 5 charges credits from the same server path that already owns the durable
generation job. The aim is simple: **a credit is spent only for a deliverable
that was requested, and a failed or cancelled variation gives it back.**

## Charge points

| Action | Charge | Key |
| --- | --- | --- |
| `startGeneration` | `variations × generation_credit_cost` | `job:<jobId>:charge` |
| `startEdit` | `edit_credit_cost` | `job:<jobId>:charge` |
| `retryJob` with failed variations | one cost per variation | `retry:<jobId>:<outputId>:<attempt>` |
| `retryJob` on a job with no variations | whole request | `retry-job:<jobId>:<attempt>` |

The charge happens **before** the job or variation row is inserted. If the
balance is insufficient, the function returns HTTP 402
`insufficient_credits` and no job row is created.

If the insert then fails, the charge is reversed:

- `job:<jobId>:reversal` when the job row could not be created,
- `retry-rollback:*` / `retry-job-rollback:*` when a retry could not start.

A reversal is a compensating ledger entry, not a refund. The balance returns to
where it was and the history shows the failed attempt honestly.

## Refund points

| Situation | Refund |
| --- | --- |
| Variation ends `failed` or `cancelled` | one cost per variation |
| Job ends with no variation rows at all | whole request |
| User cancels while variations are queued | one cost per cancelled variation |
| User cancels before planning created variations | whole request |
| Job planned successfully and completed | no refund |

`finalizeJob` is the single place that closes a job. It counts all variations.
If there are none, it refunds the whole request once per billing attempt; if
there are variations, it refunds only `failed` and `cancelled` ones. Completed
variations are never refunded.

`cancelJob` does the same immediately for queued variations, so the user sees
the refund without waiting for the worker, and `finalizeJob` later repeats the
same idempotent keys.

## Partial failure

Requesting five variations is not a promise to charge five if only two succeed.

```
requested: 5        cost each: 5
charged:   25       (before work starts)
failed:    3        refund 3 × 5 = 15
net:       10       for the 2 delivered variations
```

The ledger contains one `generation_charge` of −25 and three
`generation_refund` entries of +5, each tied to a variation and attempt.

## Duplicate submissions

- The app generates a fresh `jobId` and `clientRequestId` per submit and guards
  the button while a request is in flight.
- The server looks up `client_request_id` before charging. A retry that arrives
  after the job exists returns the existing job and charges nothing.
- The charge key is tied to `jobId`. Re-delivering the exact same job insert is
  idempotent at the ledger level.
- If the job insert fails with a unique violation:
  - when the same `jobId` already exists, the server returns that job and does
    **not** reverse the charge;
  - when only the `client_request_id` exists, the server reverses its own new
    charge and returns the existing job;
  - otherwise it reverses the charge and raises a conflict.
- Two concurrent submissions with different job IDs both charge; the losing
  insert reverses its own charge, so only the winning job is paid for.

## Retry

A retry is new work and is charged again. Refunds from the previous attempt are
not reused as credit for the retry.

- Retrying one variation charges one variation with a key that includes the
  variation and its new `attempt_count`.
- Retrying a job that never produced a variation charges the whole request with
  a key that includes `billing_attempt`.
- A retry is preflighted against the balance and charged as a batch. If a charge
  fails part-way (for example because another request spent credits
  concurrently), the entries already written are reversed and the retry does not
  start.
- A later failure of the retried variation uses a new refund key, so it can be
  refunded even though the first attempt was already refunded.

## Cancellation

- Queued variations are marked `cancelled` and refunded.
- A job cancelled while the art director is still planning is marked cancelled;
  the planning result is discarded before any variation row is created, and the
  whole request is refunded.
- A job that already completed some variations keeps those charges. Only
  unfinished variations are refunded.
- Cancelling an already terminal job does nothing and refunds nothing.

## Concurrency and overspend

`billing_apply_credit` locks the account row before reading the balance, so two
requests cannot both spend the last credits. The second charge either succeeds
against the updated balance or fails with `insufficient_credits`; it can never
produce a negative balance.

The preflight in `retryJob` is an optimisation for a clean error before any
work. The atomic deduction remains the real guarantee.

## Failure handling

- A refund failure is logged with the job ID and does not crash the worker. The
  ledger keys are idempotent, so a later finalize or retry reconciles without a
  duplicate.
- A missing settings row makes generation fail closed with `not_configured`
  rather than charging a guessed amount.
- Credit cost changes apply to new charges. Historical rows keep the amount that
  was actually charged.

## What Part 5 does not do

- No reservation/hold model; credits are charged at start and refunded on
  failure.
- No expiry of unused credits.
- No paid overage or negative balance.
- No automatic reconciliation job; the ledger is the reconciliation source.
