# Ongkirin Backend Handoff for Hann

## Purpose

This package gives Hann operational ownership of the backend stream for the R2
Academic Demo while Henry continues Flutter UI and UX work in parallel.

The target is a Chrome/Web demonstration with isolated demo data and Midtrans
Sandbox only. This package contains no secret values and is not a production
release.

## Baseline

- Repository: `nugrahahenry/ongkirin`
- Project reference: `ayqkjvvlsyblpekmencd`
- Current HEAD: `487f82b`
- Backend code baseline: `4076396`
- Previous checkout fix: `3f3a568`
- Previous Supabase secret wiring fix: `12e69c5`
- Web target: `http://localhost:51987`
- Payment environment: Midtrans Sandbox

## Verified evidence

- The Flutter Web build rendered in Chrome.
- A logged-in demo user reached cart, checkout context, courier discovery,
  server-authoritative quote, order commit, and Midtrans Snap.
- The quote displayed a server total and the payment action was enabled.
- Midtrans Sandbox opened with payment methods.
- A QRIS attempt expired with provider status `expire` and status code `407`.
- The provider status check was read-only. No real-world payment was made.
- Commit `4076396` adds `finish`, `unfinish`, and `error` callbacks from
  `ONGKIRIN_APP_ORIGIN` to the `create-payment-v2` Snap request.

## Current blockers

1. Commit `4076396` has not been deployed because the local `npx` path could
   not resolve `registry.npmjs.org`.
2. A fresh successful Sandbox settlement is not yet evidenced.
3. The expired provider status has not yet produced a verified local order-state
   transition in Chrome. Inspect `refresh-payment-status-v2` logs and the
   reconciliation RPC before retrying checkout.
4. The historical E10 approval document contains earlier candidate-state notes.
   Use current command output and this handoff as the working status.

## Ownership split

Hann owns:

- Supabase Edge Function deployment and logs
- v2 checkout and payment contracts
- payment-session fencing and retry behavior
- `refresh-payment-status-v2` and `midtrans-webhook-v2`
- migration review for the existing 001-022 ledger
- sanitized remote inventory and release-gate evidence
- backend contract and reconciliation tests

Henry keeps:

- Flutter UI/UX, design tokens, layout, and accessibility
- Chrome smoke execution and visual review
- final acceptance of the user-facing journey
- Supabase project owner, billing, Auth provider settings, and final remote
  mutation approval during the demo

Do not split the same checkout or payment function across both people. Contract
changes go through one branch or pull request and must name client impact.

## Authority transfer model

Use operational delegation for the deadline instead of sharing Henry's owner
login.

1. Invite Hann's own account to the repository and Supabase project.
2. Grant only the project access needed to inspect schema, deploy approved
   functions, and read function logs.
3. Give Hann a separate Midtrans Sandbox user when supported.
4. Keep server keys in Supabase Secrets or an approved password manager.
5. Never place `SUPABASE_SECRET_KEY`, service-role keys, Midtrans server keys,
   RajaOngkir keys, access tokens, or `.env` files in this ZIP or chat.
6. Consider permanent owner transfer only after R2 acceptance. Rotate keys,
   review billing and Auth access, and revoke old access after recovery is tested.

## Immediate assignment

### P0. Deploy the callback patch

Run from the repository root on a network that can reach the Supabase
Management API.

```powershell
npx --yes supabase@latest functions deploy create-payment-v2 `
  --project-ref ayqkjvvlsyblpekmencd
```

Keep JWT verification enabled. Do not add `--no-verify-jwt` to this function.
Verify the deployed function list and inspect logs without printing request
bodies, user rows, tokens, or secrets.

### P0. Reconcile and prove payment

- Call `refresh-payment-status-v2` for the expired demo order through the
  authenticated app path.
- Confirm `expire` is idempotent and order, payment, reservation, and cart
  state agree.
- Create a fresh cart checkout after reconciliation.
- Use the Midtrans Sandbox card simulator with Visa
  `4811 1111 1111 1114`, expiry `12/30`, CVV `123`, and OTP `112233`.
- Verify Snap opens, the callback returns to Ongkirin, settlement is observed,
  inventory is consumed exactly once, and a duplicate event does not consume
  inventory again.

Run regression paths for deny followed by settlement, cancel followed by
settlement, failure followed by settlement, unknown status, expired session,
duplicate notification, and idempotent checkout replay.

### P1. Auth and ownership evidence

- Verify email registration and password login.
- Verify Google login only after the owner configures provider and redirects.
- Verify the Henry admin role and Diego user role from server-owned profile data.
- Verify address, cart, order, and payment reads remain owner-scoped.

## Files to inspect first

- `supabase/functions/create-payment-v2/index.ts`
- `supabase/functions/refresh-payment-status-v2/index.ts`
- `supabase/functions/midtrans-webhook-v2/index.ts`
- `supabase/functions/_shared/payment_status.mjs`
- `supabase/migrations/20261219001600_e3_transaction_foundation.sql`
- `supabase/migrations/20261219001700_e3_cart_atomic_rpc.sql`
- `supabase/migrations/20261219001800_e3_commit_checkout_v2.sql`
- `supabase/migrations/20261219001900_e3_payment_session_fencing.sql`
- `supabase/migrations/20261219002000_e3_verified_payment_reconciliation.sql`
- `supabase/migrations/20261221002100_e3_retryable_payment_attempts.sql`
- `supabase/migrations/20261221002200_e3_payment_session_retry.sql`
- `test/payment_lifecycle_policy.test.mjs`
- `test/payment_reconciliation_contract.test.mjs`
- `test/edge_function_contract.test.mjs`
- `supabase/verification/e10_remote_checkout_approval.md`

## Local verification

Latest local backend contract results on this handoff are 4/4 payment lifecycle
tests, 3/3 payment reconciliation tests, 3/3 Edge Function contract tests, and
`node --check proxy/server.mjs` passed. These are source and contract checks,
not remote integration proof.

```powershell
dart analyze lib test
flutter test --no-pub
node --check proxy/server.mjs
node --test test/payment_lifecycle_policy.test.mjs
node --test test/payment_reconciliation_contract.test.mjs
node --test test/edge_function_contract.test.mjs
git diff --check
git status --short
```

Keep these flags explicit and out of the default build:
```powershell
flutter run -d chrome --web-port=51987 --no-pub `
  --dart-define=SUPABASE_URL=https://ayqkjvvlsyblpekmencd.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<owner-provided-publishable-key> `
  --dart-define=SUPABASE_AUTH_REDIRECT_URL=http://localhost:51987/ `
  --dart-define=ONGKIRIN_E3_TRANSACTIONS_ENABLED=true `
  --dart-define=ONGKIRIN_E7_ORDERS_ENABLED=true `
  --dart-define=ONGKIRIN_E7_ADDRESSES_ENABLED=true `
  --dart-define=ONGKIRIN_E7_PAYMENT_SANDBOX_ENABLED=true
```

## Remote approval matrix

| Operation | Hann may prepare | Owner approval | Evidence |
| --- | --- | --- | --- |
| Read-only schema, functions, and logs | yes | no | sanitized output |
| Deploy approved Edge Function | yes | yes | function list and logs |
| Apply or repair migration | prepare only | yes | exact file and restore point |
| Change privilege or RLS | prepare only | yes | SQL review and two-account test |
| Change Supabase secrets | prepare only | yes | secret names and smoke result |
| Change Midtrans settings or webhook | prepare only | yes | Sandbox result |
| Seed or alter demo data | prepare only | yes | isolated verification |
| Production payment or deployment | no | no | out of scope |

## Definition of done

The backend stream is complete when a fresh Chrome journey reaches successful
Midtrans Sandbox settlement, returns to Ongkirin, keeps order and inventory
evidence consistent, and records the regression paths above without exposing
secrets or personal data.

Tracking, scanner, notifications, Buy Now, subset checkout, packing
recommendations, production payments, and a Windows build remain outside this
deadline demo unless a later handoff activates them.
