# Quality audit, 2026-12-29 (baseline `1cf3d8f`)

Counts come from reading the source (test declarations), unless a line says it was run.
Coverage percentages are not listed because nothing measured them at this baseline.

## What existed

| Area | State at baseline |
|---|---|
| Home Services backend | 542 test methods in about 120 classes, real PostgreSQL 17 (Testcontainers), security matrices, migration upgrade tests, several concurrency tests, OpenAPI route drift test |
| Beauty backend | 170 tests (run locally: 170 passed, 0 failed, 0 skipped), route drift and reflective schema tests |
| Feature flags, db-routing, identity, Control BFF | 25, 44, 88 (plus 152 Python), 34 tests |
| Flutter apps | Client 480, Business 351, Control 453, Pro 297 cases; packages 260. ru/kk/en checks in all four apps |
| Native | PR emulator smoke (install, launch, screenshots), iOS unsigned build and simulator launch |
| Cross-app E2E | Manual API smoke against DEV (`ops/dev_smoke.py`) for Home Services; manual emulator captures. Nothing for Beauty |
| CI | Path-filtered workflows aggregated by `ci-gate`; layering, complexity, hardcode and registry gates; secret scan; Trivy |

## Parallel work that owns part of the scope

| Open PR | Owns | This platform therefore does not build |
|---|---|---|
| #1033 Design system | tokens, Figma, visual and accessibility checks | a second visual regression tool |
| #1031 Database platform | load workload, DR drill, partitioning, routing | database load and restore tooling |
| #1034 Marketing | Control screens, Home Services marketing | tests of those modules |
| #1035 Security | authorization, limits, supply chain scans | security scanners |
| #1036 Client app | Client Beauty and Design V2 | Client app tests |

## Quality gap matrix

| ID | Sev | Gap |
|---|---|---|
| G-01 | P0 | No automated check for breaking API changes on three OpenAPI contracts used by installed apps |
| G-02 | P0 | Beauty (a P0 launch direction) has no lifecycle test across client, salon, specialist and Control |
| G-03 | P0 | Concurrent money operations (payment confirm, reject, refund, webhook) are mostly untested |
| G-04 | P0 | No automated cross-app UI E2E and no `integration_test` in any app |
| G-05 | P1 | Client cancel racing specialist or business actions is untested |
| G-06 | P1 | No coverage measurement for Java or Flutter |
| G-07 | P1 | CI keeps no machine-readable test results, so flaky detection and release readiness have no input |
| G-08 | P1 | No scheduled full regression (only Identity has a nightly) |
| G-09 | P1 | Home Services has no response schema check across its operations |
| G-10 | P1 | No performance baseline for API or apps |
| G-11 | P2 | Visual assertions are mostly Client; many capture tests are skipped by default |
| G-12 | P2 | Control web has two browser test files and no browser E2E |
| G-13 | P2 | Screen status lives in several hand-kept matrices with different status scales |
| G-14 | P3 | `zangar_calendar`, `zangar_device` and `services/geography` have no tests |

## Defects observed on main

The register with reproduction steps is `quality/defects.yaml`.
