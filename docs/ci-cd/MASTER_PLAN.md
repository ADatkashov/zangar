# CI/CD Reliability & Optimization Platform: master plan

Started 2026-12-29. One source of shared CI/CD infrastructure changes: the CI/CD platform workstream
(branch `claude/ecstatic-gates-n9l4ga`). Other agents change their own component workflows; changes to the
gate, the dependency graph, retry policy and runner setup go through this workstream.

## Levels

| Level | Content |
|---|---|
| 1 Fast validation | format, lint, static analysis, secret scan, architecture and config validation |
| 2 Component | Flutter and backend unit tests, database tests, contract tests, shared packages |
| 3 Integration | Testcontainers, API compatibility, security regression, cross service |
| 4 Native build and smoke | Android, iOS, emulator, simulator, web |
| 5 Release validation | product E2E, deploy verification, artifact integrity, rollback readiness |

## Workstreams and file ownership

| Stream | Owns |
|---|---|
| Lead: gate and integration | `scripts/required_ci_workflows.py`, `.github/workflows/architecture.yml`, `.github/workflows/ci-gate.yml`, `tests/test_required_ci_*` |
| A Android | `scripts/emulator-smoke.sh`, `scripts/android/emulator*`, `.github/actions/android-emulator*`, the four app workflows, `dev-app-login-capture.yml`, `scripts/dev-login-capture.py` |
| B iOS | `ios.yml`, `ios-runner-recovery.yml`, `ios-testflight-dev.yml`, `.github/actions/ios-flutter-setup`, `scripts/ios/*` |
| C Failures and observability | `scripts/ci/{classify,recovery,flaky,metrics,retry_infra}*`, `ci-recovery.yml`, `ci-metrics.yml` |
| D Smart CI and caching | `scripts/ci/graph.py`, backend, package and image workflows, `scripts/affected_components.py` (minimal) |
| E Security and supply chain | `secret-scan.yml`, `scripts/ci/workflow_policy.py`, `scripts/ci/artifacts.py`, image publish integrity |
| F Database CI | `scripts/ci/migrations.py`, `.github/workflows/migrations.yml` |
| G Release, PR, portability | `scripts/ci/pr_status.py`, `infrastructure/runners/`, GitLab mapping |

## Open PRs that touch CI files (2026-12-29)

| PR | Files to keep clear of or edit minimally |
|---|---|
| #1031 database | `database-dr.yml`, `feature-flags*.yml`, `scripts/affected_components.py`, `scripts/architecture_quality.py` |
| #1033 design system | `design-system.yml`, `.gitleaks.toml` |
| #1035 security | `dependency-scan.yml`, `dependabot.yml`, database and deploy workflows, `tests/test_workflow_security.py` |
| #1036 client | `client-app.yml`, `control-app.yml`, `android-release.yml`, `ios-testflight-prod.yml` |

## Rules

No paid resources, no PROD deployment or PROD infrastructure change, no skipped or weakened required check,
no `continue-on-error` to hide failures.
