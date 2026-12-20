# E3 foundation ledger

This E3 checkpoint covers the additive transaction foundation, atomic cart
operations, checkout commit, payment session fencing, and the verified payment
reconciliation candidate. Provider calls, concurrency stress, scheduler work,
and remote deployment remain gated.

## Evidence

- Disposable PostgreSQL migrations 001–020 applied with `ON_ERROR_STOP=1`.
- `supabase/verification/e3_checks.sql` exited 0.
- Six E3 private tables had RLS enabled and no direct `anon` or `authenticated`
  table grants.
- Atomic cart RPC runtime used a synthetic authenticated claim.
- Increment quantities returned 2 then 5, set quantity returned 4, and overflow
  above 100000 raised SQLSTATE `22003`.
- Anonymous and service-role execute checks were false. Authenticated execute
  checks were true.
- `commit_checkout_v2` created one pending v2 order, invoice, selected shipping
  quote, reservation, cart claim, and `not_started` payment session.
- Replaying the same idempotency key returned the same order with one request and
  one order total.
- Checkout execute checks were denied for `anon` and `authenticated`, and allowed
  for `service_role`.
- Payment fencing runtime verified the first lease, concurrent `creating` response,
  ready resume, exact Sandbox URL allowlist, generation completion, and expired
  lease transition to `unknown`.
- Verified payment runtime applied one settlement with fraud `accept`, consumed
  reserved inventory atomically, and consumed the unchanged cart claim.
- Replaying the same event hash returned `duplicate` without changing stock or
  cart quantity.
- Pending status did not release inventory. Explicit `expire` released the held
  reservation and cancelled the order.
- Gross amount mismatch returned `review_required` and preserved the hold.
- A changed cart generation left the cart line `preserved` while payment and
  reservation fulfillment completed.
- Reconciliation RPC execute checks were denied for `anon` and `authenticated`
  and allowed for `service_role`.
- PostgreSQL `pgbench` race tests passed for duplicate event hash and two
  different event hashes on one order. Stock decremented once, the duplicate
  event ledger stayed single-row, and the paid order remained stable.

## Gate status

| Area | Status | Notes |
|---|---|---|
| Migration 016 schema foundation | PASS disposable | Quotes, requests, reservations, claims, payment sessions, and events are additive and RLS protected. |
| Migration 017 atomic cart RPC | PASS disposable | Insert, increment, set, ownership claim, overflow rejection, and execute grants were verified. |
| Migration 018 commit checkout v2 | PASS disposable | One atomic cart checkout and idempotent replay were verified. |
| v2 quote discovery and immutable snapshot | IMPLEMENTED, UNVERIFIED | `create-checkout-quote-v2` validates ownership, presence of RajaOngkir region IDs, active store, sellable stock, cart generation, and provider response, then persists a server-owned quote. Trusted region lookup and Edge runtime are not run. |
| v2 checkout concurrency and conflict matrix | PARTIAL | Ownership, snapshot, reservation, invoice, cart claim, payment session, and replay were verified. Parallel race and all typed conflicts remain. |
| payment session claim and fencing | IMPLEMENTED, PASS disposable | Claim, active lease, ready resume, generation compare-and-set, expired lease to `unknown`, and service-only grants were verified. Provider request remains unrun. |
| `create-payment-v2` Sandbox adapter | IMPLEMENTED, UNVERIFIED | Candidate uses the claim lease, validates Sandbox-only response URLs, and persists through generation fencing. No Midtrans request was made. |
| verified payment reconciliation RPC | PASS disposable | Idempotent event hash, amount and context fencing, paid inventory consumption, explicit terminal release, review hold, cart consume or preserve, service-only grant, and pgbench order races were verified. |
| `refresh-payment-status-v2` Sandbox adapter | IMPLEMENTED, UNVERIFIED | Candidate validates the status response and calls the reconciliation RPC. No Midtrans request was made. |
| `midtrans-webhook-v2` verification adapter | IMPLEMENTED, UNVERIFIED | Candidate verifies Midtrans signature and forwards only minimal fields to the reconciliation RPC. No provider notification was received. |
| webhook verification and reconciliation | PARTIAL | v2 candidate exists, while legacy webhook remains gated and concurrency delivery tests remain outstanding. |
| cart consumption after paid settlement | PASS disposable | Unchanged generation consumed, changed generation preserved, and active cart claim cleared. |
| Flutter E3 checkout and payment UI | GATED | No new UI is enabled. `ONGKIRIN_E3_TRANSACTIONS_ENABLED` defaults to `false`. |

This evidence is local and disposable. It does not authorize remote migration,
deployment, payment, or production readiness.
