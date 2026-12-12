# Testing

## Automated (no credentials required)

```powershell
flutter pub get
flutter analyze
flutter test
```

Current status at the end of Part 6 implementation:

| Check | Result |
| --- | --- |
| `flutter analyze` | no issues |
| `flutter test` | 185 tests pass |
| CI workflow | analyze, test and release APK on GitHub Actions |

### What the suite covers

- Registration/login validation, Google cancellation, session restore,
  verification gate, password reset states.
- Auth redirect policy and role-based routing.
- Profile sync fakes, ownership checks, repository error mapping.
- Upload validation, canonical storage paths, retry/idempotency, cleanup.
- Generation lifecycle, partial failure, retry, cancel, idempotency, credits.
- Billing summary/plans/history/packs, demo limits, insufficient credits,
  client manipulation rejection at the domain boundary.
- Responsive layouts 320–900 dp at 1.3× text, dark and light.

Production code uses real repositories; fakes are injected only through
`test/support/fakes.dart` overrides.

## Database and RLS checks (credentials required)

Run `scripts/verify_rls.sql` in the Supabase SQL editor. It creates temporary
rows inside a transaction, simulates two Firebase identities, checks that user A
cannot read or update user B, checks that `authenticated` cannot execute the
billing RPC, then rolls everything back.

Also run the read-only queries in
[database-setup.md](database-setup.md#verification-sql).

## Live authentication checklist (real device)

1. Register a new email account. Confirm the verification screen appears and the
   app does not enter the shell.
2. Verify the email, return to the app, tap “I've verified”. Confirm terms then
   the shell.
3. Sign out and back in. Confirm the session restores on relaunch with Remember
   me enabled.
4. Google sign-in with a real account. Confirm cancellation shows a message and
   success enters the shell.
5. Password reset: request for a registered and an unknown address; both show the
   same success state; the registered one receives a Firebase email.
6. Decode a test ID token and confirm `role: "authenticated"` (see
   [firebase-setup.md](firebase-setup.md#6-required-supabase-custom-claim-role-authenticated)).

## Live data checklist

1. Profile exists in `profiles` with the Firebase UID.
2. Project create/edit/duplicate/archive/delete persists after restart.
3. Reference upload appears under `<uid>/projects/<projectId>/references/`.
4. Gallery shows only the signed-in user's images.
5. Generation reaches completed/partial/failed; outputs appear after restart.
6. Credit balance decreases by the expected amount; failed variations refund.
7. Credit history shows the matching entries.
8. Demo plan activation updates the plan and is labelled demo.
9. Purchase screen never enables a buy action.

## Cross-user security checklist

Use two real test accounts, A and B.

- B cannot open A's project ID by deep link (`permission denied`/not found).
- B cannot fetch A's image signed URL.
- B's app never lists A's projects, images, jobs or credit history.
- Direct PostgREST call with B's token and A's `firebase_uid` returns no rows.
- B cannot update A's profile or credit account.
- B cannot execute `billing_apply_credit` or `billing_upgrade_demo`.

## Not runnable here

| Test | Reason |
| --- | --- |
| Live Firebase/Supabase calls | no credentials/project link |
| RLS script execution | no database |
| Edge Function deployment/smoke test | no project/secrets |
| Deno unit tests | Deno not installed |
| On-device Google sign-in | no device and no registered SHA-1 |
| Production-signed APK | no release keystore |

Report these as pending, never as passed.
