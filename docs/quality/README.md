# Quality platform

The first layer of ZANGAR quality engineering. Report: [FINAL_REPORT.md](FINAL_REPORT.md). Gaps and their priority: [QUALITY_AUDIT.md](QUALITY_AUDIT.md).

## Layers that exist

| Layer | Where | When it runs |
|---|---|---|
| Unit, integration, security (Java) | `services/*/src/test`, real PostgreSQL | PR, path filtered |
| Cross-role lifecycle (API level, one service) | `OrdersApiTest`, `LifecycleApiTest`, `DirectPaymentApiTest`, Beauty `CrossRoleLifecycleApiTest` | PR |
| Concurrency and idempotency | `*ConcurrencyTest`, `OrderLifecycleRaceTest`, Beauty `BookingConcurrencyApiTest` | PR |
| API compatibility | `scripts/api_contract.py`, `api-contract.yml` | PR and main, when a contract changes |
| Flutter unit and widget | `apps/*/test`, `packages/*/test` | PR, path filtered |
| Configured components (`quality/components.yaml`) with coverage and report | `quality-nightly.yml` | nightly and manual |
| Release gate | `scripts/quality/gate.py`, `quality/release-gates.yaml` | nightly (informational) |

The nightly does not run the tests of `platform/db-routing`, `platform/identity/sms-otp`, `apps/zangar_control/bff` or
`templates/spring-service`.

These are in-process API tests. They do not replace a run of the four apps against DEV.

## Commands

```bash
python -m unittest discover -s tests                 # script and gate tests
python scripts/api_contract.py --base origin/main --merge-base   # breaking API changes, committed files only
python -m scripts.quality.run plan                   # components the nightly runs
python -m scripts.quality.gate --help                # release state from run summaries
python -m scripts.quality.screens write              # SCREEN_COVERAGE.md; add --evidence <nightly artifacts> for lcov
```

Backend tests need Docker (Testcontainers).

## Rules

- A missing result is not a pass.
- A failure that passes on retry stays visible as flaky.
  `scripts/ci/flaky.py` (CI platform) reads job logs across CI attempts; `scripts/quality/flaky.py` reads the nightly
  run summaries and holds the quarantine register. They stay separate on purpose: the inputs differ (job logs vs run summaries), and only the second one holds quarantine.
- Quarantine needs an owner and an expiry, and is refused for required components.
- Defects live in `quality/defects.yaml`. An open P0 blocks a release; an open P1 caps it at `DEV_VERIFIED`.
- An intentional breaking API change needs an entry in `quality/api-breaking-allowlist.yaml` with a reason and expiry.

## Screen coverage

[SCREEN_COVERAGE.md](SCREEN_COVERAGE.md) joins the design system's screen registry with the tests. The nightly report
carries a fresh copy (`screens.md`). Executed lines show that a screen ran under test, not that it was asserted on.

## Not built yet

`integration_test`; app start and screen timings (the API baseline is in
`PERFORMANCE.md`); visual regression (design system stream, #1033); Quality Center inside
Control (the nightly HTML report is the current view); fault injection; iOS and physical device checks.

## Cross-app UI E2E on DEV

One order goes through the three apps in the Android emulator against live DEV. Each step is one dispatch of
`dev-app-login-capture.yml` from main with a successful main APK run of that app (`apk_run_id`).

| Step | role | inputs | Result |
|---|---|---|---|
| 1 | client | `verify_checkout` | places the order and logs `Order placed with number Z-…` |
| 2 | business | `chain_step: business-dispatch`, `order_number` | confirms it and assigns the DEV specialist |
| 3a | pro | `chain_step: pro-estimate`, `order_number` | accept, depart, arrive, propose the final amount (orders priced "from") |
| 3b | client | `chain_step: client-approve`, `order_number` | approves the amount (not yet run on DEV) |
| 3 | pro | `verify_pro_lifecycle`, `order_number` | accept, depart, arrive, start, complete |
| 4 | client | `chain_step: client-result`, `order_number` | the order is under completed orders |

Cancellation by the company (passed on DEV 2026-12-31, order Z-100122: runs 52987542027, 52988796679, 52989328471;
the first is red because the emulator died after the order was placed): step 1, then `chain_step: business-cancel` (role business; a pending
order is accepted first), then `chain_step: client-cancelled` (role client), both with `order_number`.

Beauty, without the Client app while its entry is off on DEV (not yet run): `chain_step: beauty-walk-in` (business; prints
`BK-…`), `beauty-perform` (pro) and `beauty-result` (business), the last two with that number as `order_number`. The
salon and the linked specialist come from `beauty-dev-demo.yml`; a start is accepted from 30 minutes before the slot.

Run the steps one after another: each needs the state the previous one left. The data is synthetic; if the fixture
business has no active offer, run `home-services-dev-device-fixtures.yml` first. Keycloak allows 5 SMS per phone per
hour, so a full chain (two Client sign-ins) fits about twice an hour. Without `order_number`, step 3 drives the first
open fixture job.

First full pass: 2026-12-30, order Z-100111 (runs 52763672137, 52767793704, 52768523997, 52769746206). Run
52763672137 is red because the emulator died after the order was placed; the other three are green. The chain is
dispatched by hand and is not part of the nightly.
