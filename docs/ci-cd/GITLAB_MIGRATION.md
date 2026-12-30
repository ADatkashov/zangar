# Migration to self-managed GitLab CI/CD

Status: readiness only. Nothing is switched, mirrored or provisioned. GitHub stays the source of truth.
A self-managed GitLab needs servers (and macOS builders): paid resources, owner approval and Terraform first.
Statements about GitLab tiers below must be re-checked against the version actually installed.

## Concepts

| GitHub Actions | GitLab CI/CD | Note |
|---|---|---|
| Workflow files | One `.gitlab-ci.yml` with `include:` per component | Components or child pipelines when large |
| `on: push` / `pull_request` | `workflow:rules` on `$CI_PIPELINE_SOURCE`, branch | Fork MRs stay outside the parent project's runners and variables |
| `paths` filters | `rules:changes` | True on schedules and manual pipelines; include the CI files in every list |
| `workflow_dispatch` + inputs | Manual pipeline with `spec:inputs` or variables, `when: manual` | Confirmation text becomes a checked input |
| `schedule` | Pipeline schedules | Configured in the project, not in YAML |
| `workflow_run` chaining | Stages and `needs` in one pipeline, or `trigger:` | TestFlight DEV becomes a downstream stage |
| `concurrency` + cancel | `interruptible`, `auto_cancel`, `resource_group` | `resource_group` for deploy and release locks |
| `jobs.needs`, `if` | `needs`, `rules` | |
| Static matrix | `parallel:matrix` | |
| `fromJSON` dynamic matrix | Generated child pipeline, or one job per component with `rules:changes` | Prefer the latter |
| Job outputs, `GITHUB_ENV` | `artifacts:reports:dotenv` | |
| `GITHUB_STEP_SUMMARY`, annotations | Job log, JUnit reports | No full equivalent |
| `runs-on` | Runner `tags` | |
| `timeout-minutes` | `timeout` | |
| `permissions`, `GITHUB_TOKEN` | `CI_JOB_TOKEN` with an allowlist; project access token where needed | |
| `secrets`, `vars` | Masked, protected, environment-scoped and file variables | Never print; re-enter values, do not export them |
| Environments, required reviewers | Environments; protected environments and deployment approvals (Premium) | On Free: protected branch plus manual job |
| Cloud OIDC | `id_tokens` | |
| `actions/cache` | `cache` keyed by lock files | Separate cache for protected branches |
| Upload/download artifact | `artifacts` and `needs`, `expire_in` | |
| Composite actions, reusable workflows | `extends`, `!reference`, `include`, CI components | |
| Marketplace actions | Pinned images or scripts | Flutter, Java, Gradle, emulator, cosign, Terraform |
| Service containers | `services` | Testcontainers needs DinD (privileged) or a dedicated runner |
| Required checks, ruleset | Protected branch + "Pipelines must succeed" + resolved threads | Merge trains need Premium |
| `ci-gate` commit status (`required_ci_workflows.py`) | Not needed: one pipeline per MR; final `ci-gate` job | |
| Build attestations, cosign keyless | Signed artifacts metadata; cosign with a managed key or own Sigstore | Public Sigstore does not trust a private GitLab issuer by default |
| GHCR | GitLab container registry | Render registry credentials change with it |
| Dependabot | Renovate or GitLab dependency scanning | |
| `gh api` in scripts | GitLab REST API | Rewrite `green_main.py`, `runner_recovery.py`, `pr_status.py` |
| `continue-on-error` | `allow_failure` | Allowed only where GitHub already has it for information |

## Workflow families

| Family | GitHub workflows | GitLab form | Phase |
|---|---|---|---|
| Fast gates | `architecture`, `secret-scan`, `ci-gate` | `validate` stage (`repo-checks.sh`, `secret-scan.sh`) | 2 |
| Apps | `client-app`, `business-app`, `pro-app`, `control-app`, `business-design` | `flutter-component.sh`, `android-dev-apk.sh`, KVM runner for the emulator | 2 |
| Shared packages | `*-package` | `flutter-component.sh` per package | 2 |
| Services and databases | `home-services`, `beauty`, `beauty-ops`, `feature-flags`, `template`, `service-package`, `db-routing`, `database-*`, `observability` | `service-component.sh` plus DB `services` | 2 |
| Identity | `identity`, `identity-extended`, `identity-spike`, `control-web-identity` | Jobs with `services` or DinD; schedule | 2 |
| Images | `*-image`, `identity-image-audit` | Build, scan, sign, push by digest; publish on protected branch only | 3 |
| iOS | `ios`, `ios-runner-recovery`, `ios-testflight-*` | macOS runner (own Macs); until then stays on GitHub | 4 |
| Terraform | `terraform`, `terraform-plan`, `terraform-apply` | Validate in MR; plan and manual apply on protected environment; state stays where it is | 3 |
| Release | `android-release` | Manual job, protected variables, `resource_group` | 4 |
| DEV operations and deploys | `*-deploy`, `*-db*`, `*-smoke`, `home-services-dev-*`, `identity-*` (provision, apply, secrets, limits, cleanup, DR), `beauty-identity-env`, `dev-*-capture` | Manual jobs on protected `dev` environment | 4 |

## Portable pieces

- `infrastructure/gitlab/entrypoints/`: the commands, callable from either system. Not yet called by GitHub
  workflows; adopting them there (each workflow owner's change) removes the duplication and the drift risk.
- `infrastructure/gitlab/example.gitlab-ci.yml`: inactive example covering one component per family.
- `scripts/`: quality gates, affected-component selection and release checks are plain Python.

## Phases without downtime

| Phase | Do | Exit criterion | Rollback |
|---|---|---|---|
| 0 Prepare | Approve cost; Terraform for GitLab and runners; backups with a tested restore; SSO; pin images by digest | Restore drill passed | Remove the resources |
| 1 Mirror | One-way push from GitHub to GitLab (pull mirroring needs Premium) | Branches and tags match for a week | Stop the push |
| 2 Shadow CI | Non-blocking pipelines on the mirror, no secrets with write access | Same verdict as GitHub per SHA on 30 consecutive main commits, every failure difference explained | Disable pipelines |
| 3 Parity | Images and Terraform plan in GitLab; publishing and apply remain on GitHub only | Digest-verified images, identical plans | Disable jobs |
| 4 Cutover | Freeze merges briefly; flip the mirror; move issues and open PRs; move deploy and release authority one environment at a time | Green pipeline and one DEV deploy and rollback from GitLab | Flip the mirror back; GitHub workflows are still present |
| 5 Retire | Disable GitHub workflows, then delete later | A full release cycle without fallback | Re-enable |

Rules: exactly one system holds deploy and signing credentials for an environment at any moment; secrets are
rotated at cutover rather than copied; parity is per component, listed from `.github/workflows` at that time.

## Verified

2026-12-29: the example passes GitLab's published CI JSON schema and `gitlab-ci-local --list`. Run locally:
`repo-checks.sh`, `secret-scan.sh`, `service-component.sh geography`. Not run: the Flutter, APK and Gradle
entrypoints, and any pipeline on a GitLab server (no server exists; no server-side CI lint).
