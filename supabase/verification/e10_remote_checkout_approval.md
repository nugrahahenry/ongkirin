# E10 remote checkout approval plan

This plan prepares the linked Supabase project for one R2 Academic Demo
checkout journey. It does not authorize any remote mutation by itself.

Project reference `ayqkjvvlsyblpekmencd` remains the target. Midtrans remains
Sandbox-only. Keep all command output free of passwords, access tokens, API
keys, personal addresses, and user rows.

## Current evidence

- The repository HEAD for this local approval plan is `9426680` before the
  retryable-payment candidate changes in this work session.
- The local Flutter client keeps E3 and E7 gates off by default.
- The last linked CLI function inventory returned no deployed functions.
- The latest linked function and migration CLI calls returned
  `TransportError`, so the management API could not provide fresh inventory.
- A read-only REST request returned HTTP 200 with zero active products.
- Read-only REST requests for `product_categories` and `stores` returned 404,
  which indicates the E1 catalog and store tables are absent from the linked
  Data API at the time of the check.
- The latest read-only REST retry returned HTTP 200 with zero rows for both
  the baseline `products` request and the `products.is_active=true` request.
  The linked project still has no active product data available for checkout.
- The latest `product_categories` and `stores` requests remain HTTP 404. The
  linked project still lacks the E1 category and store relations required by
  checkout context.
- A status-only probe with `limit=0` returned HTTP 404 for
  `product_categories`, `product_gallery`, `product_bundles`, `stores`,
  `favorites`, and all E3 tables from `e3_checkout_quotes` through
  `e3_payment_events`. Protected baseline tables returned HTTP 401 and were
  not inspected further. This is enough to keep E1–E3 gates closed without
  exporting any rows.
- Local v2 functions and migrations are candidates until the linked inventory
  proves otherwise.
- The local payment lifecycle tests cover deny, cancel, failure, expire,
  unknown status, and duplicate event hash behavior.

## Stage A read-only inventory

Run these commands without changing the project.

```powershell
Set-Location "C:\HenryDev\1HenryDev\Client-Work\rajaongkir_shipping_calculator"
npx --yes supabase@latest functions list --remote=ayqkjvvlsyblpekmencd
```

Run `supabase/verification/priority_a_read_only_audit.sql` through `psql` with
an interactively supplied database password. Store the output locally for the
owner review and do not commit it. The expected evidence must include

- migration ledger rows and schema columns
- E3 table presence and RLS state
- routine names and execution grants
- active demo store count and safe store metadata
- active demo product count without exporting product or user rows
- Auth user count and profile role counts

Stop if any expected table, RPC, RLS policy, or grant is missing. Do not use
`db push` as a substitute for this inventory.

## Stage B migration approval

Only approve the exact migrations that are absent after Stage A. The candidate
sequence is

- `verification/008_role_assignments_reconciliation.sql` when
  `public.role_assignments` is missing before E2. This targeted compatibility
  script leaves the mapping table empty and must run before `20261219001400`.
- `20261219000900` through `20261219001300` for E1 catalog and store context
- `20261219001400` through `20261219001500` for E2 ownership and privacy
- `20261219001600` through `20261219002000` for E3 transaction and payment
  reconciliation foundations
- `20261221002100_e3_retryable_payment_attempts.sql` as the follow-up required
  for deny, cancel, and failure retryability
- `20261221002200_e3_payment_session_retry.sql` as the follow-up required to
  reacquire a payment-session lease after an unknown provider response

The `20261221002100` and `20261221002200` follow-ups must only be considered
after disposable PostgreSQL validation and review of the current remote
function behavior. They keep failed attempts retryable, change the release
rule so only an explicit provider `expire` releases an inventory reservation,
and reacquire a lease after an unknown provider response.

The approval must name the migration files, target project, execution window,
and rollback or restore point. Do not apply a broad unreviewed directory.

## Stage C backend secrets

Set these through the Supabase project secret manager after owner approval.
Values must never be placed in this repository.

```text
SUPABASE_SECRET_KEY or SUPABASE_SERVICE_ROLE_KEY
RAJAONGKIR_API_KEY
MIDTRANS_SERVER_KEY
MIDTRANS_ENVIRONMENT=sandbox
ONGKIRIN_APP_ORIGIN=http://localhost:51987
```

Use the exact origin that will serve the demo Web build. Do not put the
service-role key, RajaOngkir key, or Midtrans server key in Flutter.

## Stage D v2 function deployment

Deploy only these v2 functions after Stage B and Stage C are approved.

```powershell
supabase functions deploy create-checkout-quote-v2 --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy commit-checkout-v2 --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy create-payment-v2 --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy refresh-payment-status-v2 --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy midtrans-webhook-v2 --project-ref ayqkjvvlsyblpekmencd --no-verify-jwt
```

Do not deploy the legacy checkout or payment functions for this journey.
Verify the deployed function list and inspect logs for configuration errors
without printing request bodies or secrets.

## Stage E demo data approval

Create or verify the minimum isolated demo data in the linked environment.

- one active `stores` row with RajaOngkir location ID, address, coordinates,
  packing weight, and `is_demo = true`
- active demo products with positive price, trusted weight, category, and
  sellable stock
- one test user account owned by the demo operator
- one verified address for that user with a RajaOngkir location ID
- one cart containing only active demo products

Do not seed production data, fabricate payment success, or copy personal data
into logs. The owner must approve any seed or data mutation separately.

## Stage F client gate build

After remote evidence passes, build a local Web candidate with the approved
flags. Keep these flags off in the default build.

```powershell
flutter run -d chrome --web-port=51987 --no-pub `
  --dart-define=SUPABASE_URL=https://ayqkjvvlsyblpekmencd.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key> `
  --dart-define=SUPABASE_AUTH_REDIRECT_URL=http://localhost:51987/ `
  --dart-define=ONGKIRIN_E3_TRANSACTIONS_ENABLED=true `
  --dart-define=ONGKIRIN_E7_ORDERS_ENABLED=true `
  --dart-define=ONGKIRIN_E7_ADDRESSES_ENABLED=true `
  --dart-define=ONGKIRIN_E7_PAYMENT_SANDBOX_ENABLED=true
```

The publishable key is entered locally by the owner and is not committed.

## Stage G end-to-end evidence

Capture only redacted evidence for this sequence.

1. Sign in with the demo user.
2. Read active demo catalog data.
3. Add one demo product to cart.
4. Create or select the verified address.
5. Open checkout and confirm the active demo store.
6. Discover courier services through `create-checkout-quote-v2`.
7. Select one service and verify the server-authoritative quote.
8. Commit once with a new idempotency key.
9. Create one Midtrans Sandbox session.
10. Open the Sandbox redirect and complete a permitted test outcome.
11. Refresh payment status and verify the order state.
12. Replay the same notification or status observation and verify no duplicate
    inventory consumption.
13. Record deny or failure followed by settlement and verify the reservation
    remains held until settlement.

The gate passes only with backend response evidence, order and payment state
evidence, and inventory reservation evidence. A UI screenshot alone is not an
integration test.

## Manual dashboard fallback

If the CLI keeps returning `TransportError`, use the Supabase Dashboard for
the same approved operations.

1. Open SQL Editor for project `ayqkjvvlsyblpekmencd`.
2. Run the migration files in timestamp order, stopping when a schema or
   migration-ledger check fails. Do not paste the seed file until the E1
   tables exist.
3. Run `seed/e1_demo_catalog.sql` once to create the 30 isolated demo SKUs.
4. Create or activate one demo store with a verified RajaOngkir location ID,
   address, coordinates, and packing weight.
5. Open Edge Functions secrets and add only the names listed in Stage C.
   Supabase supplies its internal `SUPABASE_URL` and service-role runtime
   values automatically. Do not create a secret with a `SUPABASE_` prefix.
6. Deploy the five v2 function folders through the CLI from a network that
   can reach the Supabase management API. The Dashboard must show all five
   function names before the Flutter gates are enabled.
7. Configure Authentication providers. Enable Email and Google, set the
   Supabase callback URL in Google Cloud, and add the Web redirect URL to the
   Supabase allowlist.

The SQL Editor path still requires the same owner approval and produces the
same evidence. It is a transport fallback, not a request to run migrations
blindly.

## Explicit approval request

Before any remote mutation, the owner must approve these separate actions.

- exact missing migration files to apply
- project secret updates for the named keys
- deployment of the five v2 functions
- creation or update of isolated demo data
- enabling the four Flutter build flags for the local demo session

No deployment or remote mutation is included in this plan.
