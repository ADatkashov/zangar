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

## Identity Platform (branch `claude/zangar-identity-keycloak-6mdeck`, ADR-007) — session 2026-12-01
Statuses: VERIFIED = executed here with real components (local Docker: Keycloak 26.8.2 digest-pinned, PostgreSQL 17, Spring template jar); CI evidence is added only after the PR runs.
- Phase I1 Audit/Architecture: VERIFIED (audit of main 6ada68b, PR #1-#4 merged, ADR-006/spike/Terraform/workflows read). ADR-007, token contract, registry entry `identity` (kind platform), selective CI rule (`platform/identity/**` selects only identity; `contract/` fans out to consumers) with unit tests.
- Phase I2 Foundation: VERIFIED locally. Dockerfile (pinned digest, optimized build), realm as code (`kc_realm.py`: apply/check/export/validate; idempotent: second apply = 0 writes), 4 public clients, per-client role gate + Control password+TOTP flow without SSO, per-client sessions/audiences/role scope.
- Tests run locally: test_identity 31/31, test_ops 3/3 (restart, DB restart, dump -> isolated restore), test_resource_server 8/8 (incl. Keycloak outage, real expiry), Spring JwtValidationTest 12/12, test_policy 9/9, repo unit tests 21/21, Terraform validate identity-dev OK.
- CI on PR #5 head e157b1e: Identity 46662973139, Architecture Gate 46662972862, Spring Template 46662972858, Terraform 46662972781, Secret Scan 46662972973 — all success (Identity ran policy, security, ops, resource-server incl. Keycloak outage, Trivy image/config). Earlier failures fixed: gitleaks false positive on a test OTP constant (now runtime-generated), relative compose path in the outage test.
- Findings fixed by real checks: `fullScopeAllowed=false` removed the `roles` claim (needs per-client scope mappings); JWKS is `no-cache` (caching is the resource server's job); `kc.sh --optimized` ignores build options set at runtime (health on main port) -> Render health check uses `/realms/master`; Keycloak TOTP secret is raw text (base32 only in UI); template now also validates non-blank `sub`, RS256 only, optional `azp` allow-list.
- Phase I4 (infra): IMPLEMENTED not applied. `infrastructure/terraform/environments/identity-dev` (workspace `zangar-identity-dev`, Neon project `zangar-identity-dev`, db `keycloak`, role `keycloak_db_user`, Render service gated by `deploy_keycloak=false`, no default plan). Plan/Apply workflows accept `identity-dev`; GitHub Environments `identity-dev-plan` and `identity-dev` (with the same secrets) must exist: not verifiable from agent token. Real Identity plan: NOT RUN. Run 46650030510 is Home Services and does not authorize Identity.
- Phase I5 (CI/CD): `identity.yml` IMPLEMENTED (policy, integration, ops, Trivy image + config); container build/publish, deploy, smoke, rollback workflows NOT STARTED (need registry + Render plan decision).
- NOT STARTED: phone OTP SPI + SMS provider abstraction (real provider needs owner approval), login theme (ru/kk/en), Flutter `zangar_identity` SDK contract (Flutter foundation absent), OIDC back-channel logout delivery test, mobile browser E2E, cross-tenant/multi-org tests (need a business service), test/prod environment files (need real domains/App Links), monitoring stack, DEV deployment, Keycloak upgrade/rollback test.
- Cost: Neon Free $0 (new project; org already had 7). Render: Keycloak measured ~580 MiB RSS idle, so the free/512 MB tier is unsuitable; smallest sensible tier is `standard` (2 GB), list price about $25/month (confirm on Render pricing before approving). Nothing paid is created.
- Owner actions: approve (a) Identity plan run and later Apply, (b) a paid Render plan (or an alternative host), (c) container registry for the image (GHCR is free), (d) real SMS provider, (e) create GitHub Environments `identity-dev-plan`/`identity-dev`, (f) branch protection requiring `Identity` checks for identity paths.
- Next action: after PR merge run `gh workflow run terraform-plan.yml -f environment=identity-dev` (plan only), review, then implement phone OTP SPI (Phase I3) with the fake provider.

## Identity session 2 (2026-12-01, after PR #5 merge)
- PR #5 merged (squash 52a3b4d) after full CodeRabbit review (16 findings, all fixed in 1b6ef23, CI green: Identity 46662973139 on e157b1e lineage; final head run set green). PR #6 (33288c5) and #7 (7a36611) merged: identity-dev reuses `dev` environments; plan workflow sets HCP workspace to local.
- REAL Identity Terraform Plan: run 46678076863 on main 7a36611: SUCCESS, 3 to add / 0 change / 0 destroy (neon_project zangar-identity-dev aws-eu-central-1 PG17 0.25 CU store_password=yes; neon_database keycloak; neon_role keycloak_db_user). Render service not planned (deploy_keycloak=false). Apply NOT RUN (requires owner permission).
- Audit findings and fixes: see platform/identity/docs/security-findings.md (F1 admin-cli direct grants FIXED; F5 public Admin Console is an OPEN owner decision).
- Owner-only GitHub/HCP settings: platform/identity/docs/github-settings.md (branch protection/secrets not readable by the agent: unverified).
- Phase I3 (PR #9): phone OTP SPI IMPLEMENTED and VERIFIED locally: 17 unit + 13 integration tests + 4 ops tests (incl. startup guards); identity suite 61 tests green. Theme visual design, E2E screenshots, change-phone flow, passkeys, back-channel logout test, perf measurements, Flutter SDK, SMS vendor comparison: NOT STARTED.

## Next actions
1. Owner: approve Terraform Apply for DEV (free resources) or say wait.
2. After apply: verify state in HCP, Neon project/db/role, run neon-bootstrap.sql, run cross-database isolation checks, record drift plan (expect no changes).
3. Home Services design doc and backend skeleton from the Spring template; deployment workflow with image digest and rollback.
4. Contracts/events, Flutter workspace.
