# Part 5 verification

## Environment

| Item | Value |
| --- | --- |
| Flutter | 3.47.2 |
| Dart | 3.13.2 |
| Repo | `E:\Projects\welcome_app`, branch `main` |
| Baseline | Part 4 commit `bbf2147` (CI run `48737307323`, green) |
| Supabase CLI | installed locally, no project linked / no credentials |
| Deno | not installed |
| Android SDK | not installed in this environment (CI builds the APK) |
| Device / emulator | none, and on-device checks were explicitly out of scope |

## Automated checks actually run

| Check | Result |
| --- | --- |
| `dart format lib test` | 149 files, no changes |
| `flutter analyze` | **No issues found** |
| `flutter test` (full suite) | **180 / 180 passed** |
| Billing-specific tests | 33 new tests across 4 files |
| `flutter build apk --release` locally | not possible: no Android SDK installed |
| CI release APK | built by GitHub Actions after push (see completion report) |

### New test files

| File | Covers |
| --- | --- |
| `test/billing/billing_domain_test.dart` | plan parsing, undecided allowance/price, summary parsing and clamping, ledger labels, pack prices |
| `test/billing/billing_repository_test.dart` | safe error mapping (402/403/401/transport), generation `insufficient_credits`, fake repository plan update, allowance grant, demo disablement, history order, packs never purchasable |
| `test/billing/billing_ui_test.dart` | Home balance chip and overview, Settings row, plan comparison, demo confirmation wording, demo server disabled, credit history, disabled purchase screen, retry on failure, signed-out message |
| `test/billing/billing_responsive_test.dart` | all five billing screens at 320/360/393/430/900 dp, 1.3× text, dark and light |

Existing tests were not deleted or skipped. `test/auth/auth_large_text_test.dart`
now overrides the billing repository so it remains network-free.

## What the automated tests prove

- A new signed-in user sees the Free plan and the welcome balance returned by the
  server layer (fake), not a client guess.
- Plans render their allowance as “to be announced” when configured as `NULL`
  and never invent a price.
- Demo activation is labelled “demo”, shows “No payment is processed”, calls the
  repository exactly once, and the current plan updates.
- A server with `demoMode = false` cannot be activated; the confirmation never
  opens and the button is disabled.
- The purchase screen has no enabled buy action and every pack is “Not available
  yet”.
- Credit history renders server entries with signed amounts and balances.
- A failed summary shows a retry that recovers.
- Signed-out access fails closed with a sign-in message.
- The Home balance chip is hidden until the server reports a balance.
- Generations and edits invalidate the billing providers, so the next read
  reflects the server balance.
- The billing surfaces survive the smallest supported width and 1.3× text in
  both appearances.

## Mocked vs. live

### Verified with mocks / static analysis

- Flutter UI, navigation and responsive behaviour.
- Domain parsing and safety clamps.
- Error-code mapping for billing and generation.
- Fake repository behaviour used by widget tests.

### Not verified in this environment

| Area | Why | Consequence |
| --- | --- | --- |
| SQL migration execution | no linked Supabase project / credentials | table/RLS/RPC syntax is reviewed but not executed |
| RPC atomicity and concurrency | same | the locking logic is reviewed, not load-tested against Postgres |
| RLS and cross-user isolation | same | policies are reviewed; no live JWT test ran |
| Edge Function deployment | no Supabase CLI project link | `billing-worker` is not deployed |
| Firebase JWKS verification | no live Firebase token | logic reuses the already-shipped Part 4 verifier unchanged |
| Live demo upgrade | no deployed function | only the fake repository path ran |
| Deno unit tests | Deno is not installed | pre-existing and new Deno tests are not executed locally |
| Release APK locally | no Android SDK | CI performs the release build |
| On-device 320–900 dp and DPI | no device/emulator | widget matrix covers 320/360/393/430/900 dp at 1.3× text |

The completion report must keep this separation. No live Supabase verification is
claimed.

## Security review performed by inspection

- Firebase ID token verified with Google JWKS; issuer/audience checked;
  `email_verified` required.
- UID taken only from the verified token.
- Service-role key only inside Edge Functions.
- RLS forced on all new tables; clients have `SELECT` only, scoped to their UID.
- Billing RPC `EXECUTE` revoked from `public`, `anon`, `authenticated`; granted
  only to `service_role`.
- Plan IDs validated against `^[a-z0-9_-]{1,32}$` and looked up server-side.
- Credit amounts, costs and allowances never accepted from the client.
- Ledger uniqueness `(firebase_uid, idempotency_key)` prevents duplicate
  deductions.
- `FOR UPDATE` account lock and `balance >= 0` constraint prevent overspend.
- Duplicate job inserts reverse only their own new charge.
- Retry preflights the balance and rolls back partial charges.
- Refunds apply only to failed/cancelled variations, never completed ones.
- Demo activation re-checks the server switch inside the RPC.
- No secrets, tokens or provider text in client code or errors.

## CI

The workflow runs `flutter analyze`, `flutter test` and
`flutter build apk --release`, then uploads the APK. The run ID and result for
this part are recorded in the completion report and in the GitHub Actions run
for the pushed commit.

## Manual checks still recommended once credentials exist

1. Apply `supabase_billing.sql`; confirm backfill leaves zero profiles without an
   account and no duplicate welcome entries.
2. Sign in as a new user; confirm Free plan and 20 welcome credits.
3. Start a 5-variation generation; confirm one −25 charge, then refunds equal to
   the failed variations.
4. Cancel a job before planning creates variations; confirm the whole request is
   refunded once.
5. Retry a failed variation; confirm one new charge and no double charge.
6. Submit the same request twice quickly; confirm one job and one net charge.
7. Attempt a charge larger than the balance; confirm HTTP 402 and no job row.
8. Enable/disable `demo_upgrades_enabled`; confirm the app follows the server.
9. Sign in as a second user; confirm no access to the first user's account,
   ledger or subscription.
10. Run the Deno tests with `deno test --allow-env supabase/functions/tests`.
