# Next task
Approved strategy: MASTER_STRATEGY.md. Follow AGENTS.md bootstrap. Last updated: 2026-11-30 (session 01Kye4p6e8xrjqhtE4ZCt9Wy).

## Baseline decisions (owner, 2026-11-30)
Spring Boot 4.2.0 / Framework 7.1 / Java 21 (ADR-004). Terraform state: HCP Terraform Free, local execution (ADR-005). OIDC: Keycloak primary, ZITADEL fallback, provisional pending spike (ADR-006). geography/feature-flags remain CI fixtures; not migrated to Spring.

## Merge status
PR #1 squash-merged to main as 76f6b6b (all required checks green on bd48220). CI on main @ 76f6b6b: Architecture Gate, Spring Template, Terraform, Secret Scan all success.

## Verified CI evidence (GitHub Actions)
- PR #1 (branch ccr-0d43fcfd-tq76tq), head 955a71c: Architecture Gate, Terraform (fmt/validate/trivy config), Secret Scan (gitleaks), Spring Template ALL success.
- Spring Template on Boot 4.2.0 (98677e2, run 46532157166): 16 tests passed (JWT 401/403, unified errors, correlation id, OpenAPI, health probes, PostgreSQL role isolation: DML ok, DDL denied, flyway_schema_history read/modify denied, later migration not auto-granted, Flyway migration), Docker build, container smoke on real PostgreSQL (separate migrate job; runtime without migration creds; readiness+liveness UP; SIGTERM graceful exit 143), Trivy image scan CRITICAL=0 with no ignore file; resolved spring-webmvc 7.1.0, Tomcat 11.0.27, Security 7.2.0, Flyway 12.11.0.
- Service Package (workflow_dispatch on branch, 98677e2): geography success, feature-flags success; container-smoke race fixed (--retry-all-errors).
- Boot 3.5.x history: Trivy found 10 CRITICAL (3.5.8) -> 2 unfixable in 6.2 line (3.5.16) -> resolved by Boot 4.
- Transient failure: Terraform init could not download neon provider (HTTP 618, GitHub); one re-run passed.

## Implemented
- Spring template (security, errors, correlation id, ECS logs, graceful shutdown, probes, migrate profile, non-root image).
- Terraform modules neon-project, neon-database, render-service; environments/dev with HCP `cloud {}` block; providers pinned; Terraform 1.17.2 in CI.
- Workflows: terraform.yml (validate), terraform-plan.yml (manual, preflight of credential presence, refuses deletes, encrypted plan artifact), terraform-apply.yml (manual, main only, environment approval, same-commit verified plan, concurrency lock, DEV only). NOT YET EXECUTED (no credentials) - IMPLEMENTED, not VERIFIED.

## BLOCKED (needs owner)
- Create HCP Terraform org + workspace `zangar-dev` (execution mode Local) and team token. Set GitHub variable TF_CLOUD_ORGANIZATION; secrets TF_API_TOKEN, NEON_API_KEY, RENDER_API_KEY, RENDER_OWNER_ID, TF_PLAN_ENCRYPTION_KEY on GitHub Environments `dev-plan` and `dev` (required reviewers on `dev`). Agent cannot read repo secrets/variables (proxy 403); the plan workflow preflight reports presence only.
- No Render/Neon resources, no deployment/rollback/failure-isolation evidence. Branch protection unreadable (403); Required CI Gate not configured.

## NOT STARTED
Keycloak spike (ADR-006 criteria), contracts/events, four Flutter apps (use CI for Flutter), Home Services domain design, Required CI Gate workflow, dependency scanning for pilots, independent deploy/rollback.
Foundation remains UNACCEPTED.

## Next actions
1. (done) PR #1 merged, main CI green.
2. Contracts/events foundation (OpenAPI conventions, idempotency, outbox in template).
3. Flutter workspace (apps/client, business, pro, control; packages) with CI builds.
4. Home Services design doc (boundaries, API, state transitions, DB ownership, flags).
5. Keycloak spike in CI; Required CI Gate job.
No KUNDE migration, AI, production provisioning or paid commitments.
