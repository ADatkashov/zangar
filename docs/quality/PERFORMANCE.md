# Performance and reliability baseline

## API baseline (Home Services)

`scripts/reliability/lab.sh` runs the service against a disposable PostgreSQL on loopback with synthetic tokens. It is a
burst from one host with no think time; the numbers compare builds and say nothing about production capacity.

Measured on 2026-12-30, 4 CPU, pool of 5, main `1ae12bd`:

| Stage | Journeys | Failed | p95 |
|---|---:|---:|---:|
| Order chain (list, create, confirm, assign, accept), 100 users | 100 | 0 | 1.9 s |
| Signed catalog, 100 | 300 | 0 | 0.13-0.25 s |
| Signed catalog, 500 | 1500 | 0 | 0.6-1.2 s |
| Signed catalog, 1000 | 3000 | 0 | 0.8-1.2 s |
| Signed catalog, 5000 | 15000 | 828-853 timeouts | 5 s (client limit) |
| Guest catalog, 100 | 300 | 120 rate limited (by design) | 0.17 s |
| STOMP sign-in and subscribe, 100 at once | 300 | 72-84 closed (QA-0023) | 0.3 s |
| Restart under load | 3000 | 800 during the outage, 0 after readiness | |

On 2026-12-28 the order chain passed 28 of 100 (`docs/engineering/observability/LOAD_TEST_RESULTS.md`).

The nightly quality run executes the `baseline` profile (orders 100, catalog 100 and 500) and fails on any failed journey
or a p95 above `scripts/reliability/budget.py`. The `full` profile is run by hand. SQL-level load is
`infrastructure/database-load` (`docs/database/LOAD_TESTING.md`).

## Open reliability items

Register: `quality/defects.yaml`. Open after this stage: QA-0021 (storage calls inside transactions), QA-0022 (writes
without a key, push without a timeout), QA-0023 (mass reconnect), QA-0024 (payment hooks take a second connection). Not measured: app start and screen timings, real
Keycloak and OTP, push delivery, Beauty under load.
