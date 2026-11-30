# ADR-005: Terraform state backend

Status: Accepted as recommendation; activation BLOCKED on owner creating an HCP Terraform organization (free tier, no payment details required for the free plan per HashiCorp docs; verify at signup).
Date: 2026-11-30

Options compared (sources checked 2026-11-30; see PR #1 notes):
| Option | Cost | Locking | Versioning/recovery | Notes |
|---|---|---|---|---|
| HCP Terraform Free | $0 up to 500 managed resources, unlimited users, 1 concurrent run | Built in, native | State versions kept per workspace (at least latest state of each workspace, last 100 overall) | Encrypted at rest, per-workspace access control, remote runs optional; use execution mode "local" so plans run in GitHub Actions |
| Cloudflare R2 via S3 backend | Free tier, cheap after | `use_lockfile` needs S3 conditional writes; R2 support NOT confirmed by official docs (only anecdotal reports) | Bucket versioning availability must be verified | Cannot rely on locking |
| AWS S3 (`use_lockfile`) | pennies, but needs an AWS account/billing | Supported natively (Terraform >= 1.10, conditional writes) | S3 versioning | Extra cloud account just for state |
| Git-committed state | free | none | n/a | Rejected: secrets in state |

Decision: HCP Terraform Free, one workspace per environment (`zangar-dev`; test/prod later, separate workspaces and tokens), execution mode local, `cloud {}` block with organization from `TF_CLOUD_ORGANIZATION`. Reason: only free option with first-class locking and state history and no extra cloud account; 500-resource limit is far above need (a handful per environment). Re-evaluate at ~400 resources or if run concurrency of 1 becomes limiting (migration path: `terraform init -migrate-state` to S3 with `use_lockfile`).
Security: state contains `neon_role.password` and any secret env vars; restrict workspace access, use team tokens per environment, never share state outputs. Prod uses a separate organization project and token not available to DEV workflows.
Recovery: restore a previous state version from the workspace UI/API, then `terraform plan` to confirm no drift. Import: `terraform import` against the workspace.
Bootstrap (owner): 1) create HCP org and workspace `zangar-dev` with execution mode Local; 2) create a team token limited to that workspace; 3) set GitHub repo variable `TF_CLOUD_ORGANIZATION` and secrets `TF_API_TOKEN`, `NEON_API_KEY`, `RENDER_API_KEY`, `RENDER_OWNER_ID`, `TF_PLAN_ENCRYPTION_KEY` (random 32+ chars) on GitHub Environments `dev-plan` and `dev` (required reviewers on `dev`).
