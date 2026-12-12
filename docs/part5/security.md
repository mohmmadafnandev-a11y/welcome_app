# Security model

## Authentication

`billing-worker` and `generation-worker` are deployed with
`--no-verify-jwt` because Supabase cannot verify Firebase tokens. Each function
therefore verifies the Firebase ID token itself:

1. Read `Authorization: Bearer <token>`.
2. Verify the signature against Google's Firebase secure-token JWKS
   (`jose@6.3.1`).
3. Require issuer `https://securetoken.google.com/<project>` and audience
   `<project>`.
4. Require a non-empty `sub` (the Firebase UID) of a sane length.
5. Require `email_verified = true`.

A missing, invalid or unverified token is rejected before any database work. The
UID comes only from the verified token; no request body or query parameter can
select another user's account.

## Authorization

- Every action in `billing-worker` uses the verified UID.
- `upgrade` accepts a plan ID, never a price, allowance or balance. The server
  validates the slug and looks the plan up in `public.plans`.
- `history` clamps `limit` and `offset` server-side and filters by the verified
  UID.
- `packs` always reports `purchasesAvailable = false` in Part 5.

## Service role

- Only Edge Functions hold `SUPABASE_SERVICE_ROLE_KEY`.
- The Flutter app ships only the Supabase anon key and Firebase public config.
- No service-role key, Firebase admin credential or provider key is committed.
- The AI provider keys are read only in `generation-worker`; `billing-worker`
  explicitly does not require them.

## Row-level security

RLS is enabled and forced on every Part 5 table.

| Table | Client access |
| --- | --- |
| `billing_settings` | none (revoked) |
| `plans` | `SELECT` active rows |
| `credit_packs` | `SELECT` all rows |
| `credit_accounts` | `SELECT` own row |
| `credit_transactions` | `SELECT` own rows |
| `subscriptions` | `SELECT` own row |
| `credit_purchases` | `SELECT` own rows |

Ownership compares `firebase_uid` with `auth.jwt() ->> 'sub'`. There are no
client `INSERT`, `UPDATE` or `DELETE` policies, so a client cannot alter a
balance, plan, subscription or ledger row even with a forged request body.

## RPC privileges

The four billing RPCs are `security definer` with `search_path = public`:

- `billing_ensure_account(text)`
- `billing_apply_credit(...)`
- `billing_upgrade_demo(text, text)`
- `billing_period_usage(text)`

`EXECUTE` is revoked from `public`, `anon` and `authenticated`, and granted only
to `service_role`. The provisioning trigger calls the definer function
internally as its owner.

## Data minimisation

- The ledger stores a description and internal reference IDs, never card data,
  email addresses or provider secrets.
- Provider errors are mapped to safe codes; raw provider text is not returned.
- Function logs include job IDs and error codes, not tokens or keys.
- The app never displays another user's plan, balance or history.

## Abuse resistance

- Charges are atomic and cannot overspend.
- Idempotency keys prevent duplicate charges on retries.
- Retry preflights the balance and rolls back partial charges.
- Demo activation is a server switch, not a client flag.
- Credit costs and plan values are read from the database, not from the request.
- Purchases cannot be granted because no purchase writer exists in Part 5.

## Before production

1. Set `billing_settings.demo_upgrades_enabled = false`.
2. Keep the service-role key and AI keys in Supabase secrets only.
3. Re-run the security review after adding a payment webhook; webhook
   verification must happen before any credit is granted.
4. Consider rate limiting the billing function if plan/history traffic grows.
