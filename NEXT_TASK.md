# Next task
Approved strategy: MASTER_STRATEGY.md. Follow AGENTS.md bootstrap. Last updated: 2026-11-30 (session 01Kye4p6e8xrjqhtE4ZCt9Wy).

## Verified CI evidence (GitHub Actions, not assumed)
- main @ 9ab2b14: Architecture Gate success (46527264913); Spring Template success on workflow_dispatch (old template, 46527998556); Database Isolation success @ 6f36f92 (46525999431; earlier 29c162a failed, fixed by 6f36f92).
- Service Package (geography) first run 46527993527 FAILED: curl "connection reset" race in container smoke test; fixed with `--retry-all-errors` on PR #1 branch.
- Branch ccr-0d43fcfd-tq76tq / draft PR #1 (not merged; main is authorized but this session was told to use the branch):
  - Spring Template: 16 tests incl. real PostgreSQL role isolation (DML ok; DDL, flyway history read/modify denied; later migration not auto-granted), 401/403/correlation-id/OpenAPI tests PASSED; container smoke against real Postgres (separate migrate job, runtime w/o migration creds, readiness/liveness UP, SIGTERM graceful) PASSED.
  - Trivy image scan FOUND 10 fixable CRITICAL CVEs in Spring Boot 3.5.8 (tomcat, spring-security, spring-webmvc) -> Boot 3.5.16 + Tomcat override 10.1.62 (d0457c5) leaves 2 CRITICAL: spring-webmvc 6.2.19 CVE-2026-47884 (XsltView RCE) and CVE-2026-47890 (SSE with views); fix exists only in Spring Framework 7.x. Gate is intentionally RED on PR #1. Owner decision needed: (a) time-boxed documented .trivyignore (template uses neither XsltView nor SSE) or (b) migrate to Spring Boot 4. Agent did not suppress (security gate bypass).
  - Terraform workflow (fmt, init -backend=false -lockfile=readonly, validate, trivy config): success @ 1373928+. Secret Scan (gitleaks): success.

## Implemented this session
- templates/spring-service: Gradle wrapper (8.14.3), Spring Security JWT resource server (deny-by-default, local JWKS validation), unified ApiError (401/403/404/500/validation), X-Correlation-Id filter + MDC, ECS structured logging, graceful shutdown, liveness/readiness (db), springdoc OpenAPI json, Micrometer Prometheus (authenticated), Flyway disabled at runtime; one-shot `migrate` profile holds migration credentials; non-root Dockerfile.
- infrastructure/terraform: modules neon-project, neon-database, render-service; environments/dev; provider versions pinned (neon 0.18.0, render 1.9.1), lock file committed; resource types verified from provider schemas. Runtime DB role via infrastructure/scripts/neon-bootstrap.sql because API-created Neon roles are neon_superuser members (Neon docs).
- CI: secret-scan.yml, terraform.yml; pinned Trivy docker image (trivy-action tag 0.28.0 does not resolve).

## NOT done / status
- IMPLEMENTED+VERIFIED: items above marked passed. Spring Template workflow overall: RED (Trivy only).
- BLOCKED: Terraform plan/apply (no NEON_API_KEY / RENDER_API_KEY / RENDER_OWNER_ID; no state backend chosen - owner decision, may be paid). No Render/Neon resources exist. No deployment, rollback or failure-isolation evidence.
- NOT STARTED: terraform plan/apply workflows, drift job; OIDC provider choice (Keycloak vs hosted) and F06 beyond template resource-server; contracts/events (F07); four Flutter apps (F09; Flutter not installed locally, use CI); pilots geography/feature-flags migration to template; Home Services design; Required CI Gate + branch protection (API returned 403 - token cannot read protection); dependency scanning for pilots; contract tests.
- Foundation remains UNACCEPTED.

## Next actions in order
1. Owner decision on the 2 spring-webmvc CVEs (see above); everything else in Spring Template passes (tests + container smoke). Then merge PR #1.
2. Owner decisions: Terraform state backend; Render/Neon credentials as GitHub Environment secrets (never in Git).
3. Add terraform-plan workflow_dispatch (environment-gated), then DEV plan once credentials exist.
4. Choose OIDC provider (evaluate Keycloak on Render vs hosted OIDC; cost) via ADR.
5. Flutter workspace (apps/client, business, pro, control + packages) with CI build; F07 contracts; Home Services domain design doc.
No KUNDE migration, AI, production provisioning or paid commitments.
