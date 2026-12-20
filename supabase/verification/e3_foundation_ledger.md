# E3 foundation ledger

This is the first E3 checkpoint. It covers the additive transaction foundation
and atomic cart operations only. Checkout v2, payment sessions, provider
reconciliation, and scheduler work remain gated.

## Evidence

- Disposable PostgreSQL migrations 001–017 applied with `ON_ERROR_STOP=1`.
- `supabase/verification/e3_checks.sql` exited 0.
- Six E3 private tables had RLS enabled and no direct `anon` or `authenticated`
  table grants.
- Atomic cart RPC runtime used a synthetic authenticated claim.
- Increment quantities returned 2 then 5, set quantity returned 4, and overflow
  above 100000 raised SQLSTATE `22003`.
- Anonymous and service-role execute checks were false. Authenticated execute
  checks were true.

## Gate status

| Area | Status | Notes |
|---|---|---|
| Migration 016 schema foundation | PASS disposable | Quotes, requests, reservations, claims, payment sessions, and events are additive and RLS protected. |
| Migration 017 atomic cart RPC | PASS disposable | Insert, increment, set, ownership claim, overflow rejection, and execute grants were verified. |
| v2 quote discovery and immutable snapshot | NOT RUN | RPC and trusted RajaOngkir adapter are not implemented or enabled. |
| v2 checkout idempotency and reservation | NOT RUN | Requires transaction RPC implementation and concurrency tests. |
| payment session claim and fencing | NOT RUN | Requires sandbox provider adapter and durable state transitions. |
| webhook verification and reconciliation | NOT RUN | Existing legacy webhook is not an E3 acceptance implementation. |
| cart consumption after paid settlement | NOT RUN | Requires verified payment finalization path. |
| Flutter E3 checkout and payment UI | GATED | No new UI is enabled. `ONGKIRIN_E3_TRANSACTIONS_ENABLED` defaults to `false`. |

This evidence is local and disposable. It does not authorize remote migration,
deployment, payment, or production readiness.
