# E2 acceptance ledger

This ledger follows `docs/engineering/E2-TEST-PLAN.md` from the Master Engineering Handoff.
It records local evidence only. No remote Supabase mutation or deployment is implied.

## Evidence sources

- Disposable PostgreSQL run with migrations 001–015 and synthetic accounts.
- `e2_privilege_checks.sql` on the disposable database.
- Flutter unit and widget tests in `test/`.
- Static analyzer and proxy syntax checks.

## Scenario status

| ID | Status | Evidence or blocker |
|---|---|---|
| E2-01 | PARTIAL | Guest active product read was verified on disposable DB. Full category, gallery, bundle, and store matrix needs isolated runtime coverage. |
| E2-02 | PARTIAL | Guest profile and payment reads were denied. Full guest private-table matrix is not run. |
| E2-03 | PASS | Metadata `role=admin` was ignored and the profile remained `user`. |
| E2-04 | PARTIAL | Column grants allow own `full_name` and `phone` updates. Actual authenticated Data API request is not run. |
| E2-05 | PASS | Role, ID, timestamp, and role-assignment writes are denied by grants and disposable checks. |
| E2-06 | NOT RUN | Requires two real authenticated identities and owner isolation requests. |
| E2-07 | NOT RUN | Requires favorites owner and inactive-product runtime requests. |
| E2-08 | PARTIAL | Other-owner order reads were denied in disposable runtime. Full order-item, quote, payment, and invoice matrix is not run. |
| E2-09 | PASS | Safe payment metadata was readable and `select=*`, raw response, token, and transaction ID access were denied. |
| E2-10 | PASS | Direct product writes and role-assignment access were denied. |
| E2-11 | PASS | Authenticated and anonymous direct `finalize_paid_order` execution were denied. |
| E2-12 | NOT RUN | Requires owner and cross-owner default-address RPC requests. |
| E2-13 | PASS | Existing legacy admin profiles were demoted to `user` by the disposable E2 migration. |
| E2-14 | NOT RUN | Admin provisioning is intentionally held for separately approved UUID verification. |
| E2-15 | NOT RUN | Requires an actual provisioned admin JWT and demotion retest. |
| E2-16 | NOT RUN | Requires isolated Supabase Auth flows for password, invalid password, verification, and recovery. |
| E2-17 | NOT RUN | Google provider and callback are gated pending dashboard verification. |
| E2-18 | NOT RUN | Requires OAuth cancel, replay, unexpected callback, and expired-code runtime cases. |
| E2-19 | NOT RUN | Requires browser reload during SDK auth initialization. |
| E2-20 | NOT RUN | Requires expired-token concurrent request testing against Auth. |
| E2-21 | NOT RUN | Requires revoked refresh, offline, and provider-unavailable cases. |
| E2-22 | PARTIAL | Commerce cache clearing on session change is covered by `test/e2_auth_gate_test.dart`. In-flight request cancellation needs runtime coverage. |
| E2-23 | NOT RUN | Requires logout, back, reload, and callback-remnant browser cases. |
| E2-24 | NOT RUN | Guest intent and login-cancel navigation flow is not enabled for acceptance. |
| E2-25 | NOT RUN | Requires valid and expired password-recovery callbacks. |
| E2-26 | PARTIAL | Unsupported redirect schemes are rejected and Google is gated without SDK configuration. Native and provider configuration are not verified. |
| E2-27 | PARTIAL | Existing models, REST adapter, and E1 widget regression tests pass. Full isolated catalog and favorites compatibility is not run. |
| E2-28 | PASS | `flutter test --no-pub` passed 23 tests, analyzer exited 0 with informational findings only, and proxy syntax check exited 0. |

## Gate result

The local candidate and disposable structural checks pass. The E2 acceptance gate remains **BLOCKED** until the `NOT RUN` scenarios that require an isolated Supabase Auth runtime are executed and recorded. This ledger must not be used as a production-readiness claim.
