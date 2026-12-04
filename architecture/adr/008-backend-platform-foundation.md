# ADR-008: Backend Platform Foundation (transition plan from Identity Foundation)

Status: Accepted by the owner on 2026-12-03 (chat: "Принимаю ADR-008, делай API бронирования"). The first business vertical is Home Services; its booking API is `services/home-services`. Items 1-10 are implemented incrementally; see NEXT_TASK.md for what is actually done.
Date: 2026-12-03

## Context
Identity (ADR-006/007) is an independent platform on free infrastructure: Keycloak, realm-as-code, per-client browser flows (consumer, business, pro, control), phone OTP SPI, passkeys, recovery codes for operators, safe phone change, audit events, session management. Business services (taxi, delivery, food, ...) do not exist yet. `services/feature-flags` and `services/geography` are CI fixtures that prove the Spring template and database isolation, not production dependencies.

## Decision (proposed)
Build a thin Backend Platform Foundation that every future business service reuses, before any business vertical:

1. **Service template (Spring Boot, Java 21)** - the existing `templates/` is the only starting point. Adds: structured JSON logging with correlation id, health/readiness endpoints, Micrometer metrics, graceful shutdown, configuration only from environment, Flyway migrations under the service's own database role.
2. **Keycloak integration (resource server only)** - services validate JWTs locally: issuer, JWKS (cached, tolerant of Keycloak sleeping), `exp`/`nbf` with small leeway, algorithm allow-list (RS256/ES256), **audience** `zangar-api` (control API: `zangar-control-api`). A service never calls Keycloak at request time (the Identity outage test already proves this). Identity stays optional at runtime.
3. **RBAC** - realm roles `consumer`, `business`, `pro`, `control` from the token; authorization is declared per endpoint (deny by default), never inferred from the client. `control` is additionally bound to the control API audience. Fine-grained permissions belong to each service, not to Keycloak.
4. **Tenant isolation** - business and pro accounts carry an organisation claim (protocol mapper, declared in realm-as-code). Every repository method takes the tenant from the validated token, never from request input; each table has a tenant column enforced by tests (a second tenant must see nothing). Row-level security in PostgreSQL is evaluated per service when data volume justifies it.
5. **API contracts** - OpenAPI per service, in the service folder, linted in CI; consumer-driven contract tests for service-to-service calls; breaking change = new version path. Errors use one problem+json shape with stable codes; no PII in errors.
6. **PostgreSQL ownership (ADR-002)** - one database and role set per service on Neon (separate Terraform state per service), no cross-service SQL, projections through APIs/events, migrations run by a provisioning role, runtime role is least-privilege (same `db-privileges` test as Identity).
7. **Observability** - metrics (RED + JVM), JSON logs with correlation id and no personal data, `/health` minimal, tracing optional (OpenTelemetry, off by default on free tiers). Dashboards and alerts are code in the service folder.
8. **Feature flags** - the `feature-flags` fixture graduates into a platform service only after owner agreement; until then flags are static configuration with server-side evaluation (client apps never decide entitlement). Backend-controlled activation per ROADMAP.
9. **Independent CI/CD** - one workflow per service with path filters, the service's own image and digest, deploy by digest, rollback with schema-compatibility confirmation (identical to `identity-deploy`). A change to one service never redeploys another. The architecture gate (registry, impact, dependencies) stays mandatory.
10. **Flutter Foundation for four apps** - `packages/zangar_identity` (PKCE, secure storage, refresh, logout, cold-start wake-up, recovery and phone-change deep links) plus a shared design-system package (theme tokens light/dark, RU/KK/EN), per-app shells (ZANGAR, Business, Pro, Control) with role isolation tests. No business screens.

## Order of work
A. Template hardening and a reference "whoami" service that proves items 1-5 end to end against a real Keycloak (CI). B. Tenant claim + isolation test kit. C. Per-service Terraform/CI generator. D. Flutter foundation packages and four empty shells with the SDK harness. E. Observability baseline. F. Owner review gate, then the first business vertical (chosen by the owner).

## Free-tier and cost rules
Every service must fit Render Free (512 MB) and Neon Free per ADR-005/free-tier rules until the owner decides otherwise; no paid SMS, no domains, no keep-alive traffic. A service that does not fit is a blocker to report, not a reason to upgrade.

## Risks
Render Free cold starts (60-120 s) affect first requests: clients use the SDK wake-up and every call has a bounded timeout. Neon Free compute limits constrain concurrency per project. Shared free-tier build minutes bound CI parallelism.

## Verification
Reference service passes: audience/issuer/expiry/algorithm tests, role matrix, tenant isolation, Keycloak outage tolerance, DB least privilege, contract lint, rollback rehearsal on an isolated environment.

## Not decided here
Business verticals, payment providers, real SMS provider, domains, paid tiers: all owner decisions.
