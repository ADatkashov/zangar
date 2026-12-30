# CI/CD architecture

```
pull request / push to main
  -> path-filtered component workflows (lint, tests, builds, scans, migrations)
  -> CI recovery: re-runs only positively transient failures, bounded
  -> iOS runner recovery: re-runs iOS jobs that never got a runner
  -> CI Gate V2: one status, ci-gate or main-gate
  -> merge (by hand) -> DEV deploys and TestFlight DEV (their own gates) -> PROD only by hand
```

| Part | Document |
|---|---|
| Gate | [REQUIRED_CI_GATE](REQUIRED_CI_GATE.md) |
| Which workflows a change starts | [SMART_CI](SMART_CI.md), [DEPENDENCY_GRAPH](DEPENDENCY_GRAPH.md), [CACHE_STRATEGY](CACHE_STRATEGY.md) |
| Failures and retries | [FAILURE_CLASSIFICATION](FAILURE_CLASSIFICATION.md), [RETRY_POLICY](RETRY_POLICY.md) |
| Android, iOS | [ANDROID_RELIABILITY](ANDROID_RELIABILITY.md), [IOS_RELIABILITY](IOS_RELIABILITY.md) |
| Databases | [QUALITY_GATES_DATABASE](QUALITY_GATES_DATABASE.md) |
| Security | [SECURITY_MODEL](SECURITY_MODEL.md) |
| Pull requests and release | [PR_MANAGEMENT](PR_MANAGEMENT.md), [ARTIFACT_MANAGEMENT](ARTIFACT_MANAGEMENT.md) |
| Metrics and cost | [RELIABILITY_BASELINE](RELIABILITY_BASELINE.md), [COST_OPTIMIZATION](COST_OPTIMIZATION.md) |
| Runners, portability | [RUNNER_ARCHITECTURE](RUNNER_ARCHITECTURE.md), [GITLAB_MIGRATION](GITLAB_MIGRATION.md) |
| Operations | [RUNBOOK](RUNBOOK.md), [WORKFLOW_REGISTRY](WORKFLOW_REGISTRY.md) |

Trust rules: automation that holds write permission (`ci-gate`, `ci-recovery`, `ios-runner-recovery`) runs only
default-branch code and never checks out pull request code. Secrets are used only by manual, environment-bound or
main-only workflows. No paid runner or service is used.
