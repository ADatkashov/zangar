# GitHub / HCP settings that only the owner can apply (Identity)

Checked from the agent session on 2026-12-01 (repo `ADAtkashov/zangar`: **public**, personal account, default branch `main`):
- `GET branches/main/protection` returns 403 and the Actions/Environments/secrets endpoints are blocked for the agent token: **branch protection, required reviewers and secrets could NOT be read or verified.** The rulesets list is empty (0). Nothing below is claimed as configured.
- On a public repository, environments with required reviewers, branch protection and rulesets are available on the free plan.

## Current state (verified by workflow runs, not by the settings API)
- Terraform Plan for `identity-dev` runs and succeeds on `main` using the existing `dev-plan` environment secrets (run 46678076863). Environments `identity-dev` and `identity-dev-plan` were auto-created by GitHub when first referenced and are EMPTY.
- HCP workspace `zangar-identity-dev` exists (auto-created by `terraform init`); the plan workflow switches it to local execution (ADR-005).

## Steps (Settings -> Rules / Environments / Secrets and variables)
1. **Ruleset for `main`**: require a pull request; require status checks `foundation-gate`, `template`, `registry`, `impact`, `validate`, `gitleaks`; block force pushes and deletion. Do not directly require `Identity ...` checks: they only run for identity paths and a never-started required check blocks unrelated PRs. `foundation-gate` stays the universal gate.
2. **Environment `dev-plan`** (already holds the secrets): deployment branches = `main` only.
3. **Environment `dev`** (apply/deploy approval): Required reviewers = the owner; deployment branches = `main`.
4. Optional stronger isolation: create `identity-dev-plan` and `identity-dev` with the same protections and secrets, then set the repository variable `IDENTITY_DEDICATED_ENVIRONMENTS=true` (the workflows switch automatically).
5. Secrets (environment level, never in the repo): `TF_API_TOKEN` (HCP team token limited to workspace `zangar-identity-dev`, ideally separate from the Home Services token), `NEON_API_KEY`, `RENDER_API_KEY`, `RENDER_OWNER_ID`, `TF_PLAN_ENCRYPTION_KEY`; variable `TF_CLOUD_ORGANIZATION` (=ADatkashov). Deploy-only variables, set after Apply: `IDENTITY_RENDER_SERVICE_ID`, `IDENTITY_PUBLIC_URL`.
6. **Actions -> General -> Workflow permissions**: read-only default (workflows request more per job); require approval for workflows from first-time contributors.
7. **Packages**: the first publish creates `ghcr.io/adatkashov/zangar-identity` as **private** and it stays private until the owner decides. Render needs a read-only registry credential for a private package (stored as a Render registry credential, not in Terraform state).
8. Enable Dependabot alerts/security updates and secret scanning with push protection (free for public repositories).
