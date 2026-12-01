# Next task
Approved strategy: MASTER_STRATEGY.md. Follow AGENTS.md bootstrap. Last updated: 2026-12-01.

## Baseline decisions
Spring Boot 4.2.0 / Framework 7.1 / Java 21 (ADR-004). Terraform state: HCP Terraform org `ADatkashov`, workspace `zangar-dev`, local execution (ADR-005). OIDC: Keycloak 26.8.x primary, ZITADEL fallback (ADR-006, spike done). geography/feature-flags are CI fixtures only.

## Infrastructure status
- GitHub Environments/secrets: workflow Preflight confirmed presence (not validity by itself) of TF_CLOUD_ORGANIZATION, TF_API_TOKEN, NEON_API_KEY, RENDER_API_KEY, RENDER_OWNER_ID, TF_PLAN_ENCRYPTION_KEY. Their validity is VERIFIED by a successful init/plan against HCP Terraform, Neon and Render providers. Secrets/environments API is not readable from agent sessions (proxy 403); protection rules/required reviewers were NOT inspected.
- Terraform Plan on main @ d4710b1: run 46650030510 SUCCESS (earlier run 46643648838 @ 76f6b6b also success). Plan: 3 to add, 0 to change, 0 to destroy: neon_project `zangar-dev` (aws-eu-central-1, PG 17, 0.25 CU, 6h history, Free plan), neon_database `zangar_home_services`, neon_role `home_services_migrator`. No Render service planned (no deployable backend yet). Cost: $0 (Neon Free: 100 projects, org currently has 7 unrelated projects incl. kunde-dev which Terraform does not touch; HCP Free <=500 resources; no Render resource).
- Terraform Apply: NOT RUN. Awaiting explicit owner go-ahead (AGENTS rule; DEV environment approval gate is the second control). Command after approval: `gh workflow run terraform-apply.yml --ref main -f environment=dev -f plan_run_id=46650030510` (valid only while main stays at d4710b1; otherwise re-plan).
- No Render or Neon resources created by Terraform yet. HCP state still empty. Deployment/rollback: NOT STARTED.
- Plan artifact now OpenPGP AES-256 with integrity protection (tamper test: rc=2). Apply verifies plan run path/event/branch/conclusion/sha.
- Open risk: Neon API-created roles are neon_superuser members; cross-database isolation inside one Neon project must be verified after apply (see infrastructure/terraform/README.md). neon-bootstrap.sql is idempotent but has not been executed against Neon.

## CI evidence (main d4710b1 / PR #3 head 34dc3dc)
Architecture Gate, Spring Template (16+ tests, PostgreSQL isolation, container smoke, Trivy CRITICAL=0), Terraform validate/trivy config, Secret Scan, Identity Spike (Keycloak 26.8.2, 18/18 checks incl. PKCE, JWT, refresh rotation+reuse detection, logout, admin session revoke, RBAC, tenant claim, template 401/403/200) all success. Identity Spike run 46649592040. Transient: terraform provider downloads from github.com failed twice ("HTTP 618", "bad response"); init now retries 3x.
Bugs found and fixed through real checks: invalid YAML in plan workflow (plan run on push failed), template did not check `aud` (now required via OIDC_AUDIENCE), spike realm lacked `sub`.

## NOT STARTED / remaining
Required CI Gate + branch protection (cannot read/set via agent token; owner must require: Architecture Gate/foundation-gate, Spring Template, Terraform, Secret Scan), independent deploy/rollback workflow (needs a deployable backend + Render service), Contracts & Events (OpenAPI versioning, idempotency, outbox), four Flutter apps (Flutter not installed in agent env; use CI), Home Services domain design and MVP, nightly regression, dependency scanning for fixtures, ZITADEL spike, SMS OTP feasibility (no paid SMS), Keycloak hosting cost on Render.
Foundation remains UNACCEPTED.

## Next actions
1. Owner: approve Terraform Apply for DEV (free resources) or say wait.
2. After apply: verify state in HCP, Neon project/db/role, run neon-bootstrap.sql, run cross-database isolation checks, record drift plan (expect no changes).
3. Home Services design doc and backend skeleton from the Spring template; deployment workflow with image digest and rollback.
4. Contracts/events, Flutter workspace.
