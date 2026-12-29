# ADR-023: Feature Flags graduate to a platform service

Status: Accepted by the owner on 2026-12-28 (chat: "Fixture → platform service", then confirmed
gate scope `beauty.partner_cabinet` and code-only PR). This fulfils ADR-008 point 8; ADR-008 itself
is not superseded.
Date: 2026-12-28

## Context
ADR-008 point 8 kept `services/feature-flags` a CI fixture and allowed graduation into a platform
service only after owner agreement: until then flags were static configuration with server-side
evaluation. The fixture proved packaging, HTTP startup and independent CI selection; it had no
persistence, no API and no consumers. Production flags meanwhile exist only inside Home Services
(marketing, `mkt_feature_flag`, ADR-014), so every new domain would otherwise grow its own flag
table, toggle API and audit trail. Beauty launched on DEV (PR #1017/#1018) with no remotely
controlled kill switch for its partner cabinet.

## Decision
Graduate `services/feature-flags` into a production platform service (`kind: platform`,
`scope: platform`, `implementation: own-pipeline` in `service-registry.yaml`), built from the
Spring template baseline like Beauty/Home Services, with its own database `zangar_feature_flags`
(roles `flags_migrator`/`flags_app`, unchanged from the local fixture), own workflows
(`feature-flags.yml`, `feature-flags-image.yml`) and signed digest-published images.

Contract (`services/feature-flags/api/openapi.yaml`, contract-tested against the handlers):
- `GET /api/v1/feature-flags/{key}` — evaluation for any authenticated platform token
  (audience `zangar-api`). Fail closed: an unknown key is disabled.
- `GET /api/v1/control/feature-flags` and `PUT /api/v1/control/feature-flags/{key}` — role
  `control` **and** audience `zangar-control-api`. Every toggle writes an append-only
  `feature_flag_audit` row (actor subject, previous value) in the same transaction.

Beauty is the first declared consumer (`beauty.dependencies: [feature-flags]`). It evaluates
`beauty.partner_cabinet` (seeded `true`) over HTTP with the caller's bearer token, bounded
timeouts (1 s connect / 3 s total), before `/api/v1/partner/**` handlers run. Unconfigured,
unreachable or off means `403 feature_disabled`; control and public surfaces are unaffected.
Consuming-service readiness must never depend on this service.

Scope limits: this ADR covers the service, its contract and the Beauty consumer gate. It does
not deploy anything: Neon/Render provisioning for `zangar_feature_flags` is a separate scoped
Terraform step with owner-approved apply. Home Services marketing flags are not migrated.

## Alternatives
- Keep per-service flag tables (extend the `mkt_feature_flag` pattern to Beauty): rejected by
  the owner in favour of one platform service; it duplicates toggle/audit/CI per domain.
- Static configuration only (ADR-008 fallback): rejected; no runtime control from Control.
- Graduate the fixture but connect nobody: rejected; a platform service without a consumer is
  speculative infrastructure, and the registry forbids undeclared/speculative dependencies.
- Gate all of Beauty behind one master flag: rejected as too coarse; the cabinet gate was
  confirmed instead.

## Consequences
- New declared runtime dependency `beauty -> feature-flags` (business -> platform, allowed;
  the validator keeps fixture and business-to-business dependencies forbidden).
- A sleeping free-tier flags instance fails the Beauty cabinet closed until it wakes; partner
  calls are bounded to ~3 s so they never hang on a cold start. Rollout order matters: deploy
  the platform service and set `FEATURE_FLAGS_URL` on Beauty before relying on the cabinet.
- Flag state is platform data, not tenant data: keys are global, toggle authority is Control
  only, and consumers must never derive entitlement from client-side flag reads (ADR-008).
- Operating cost: one more free-tier service to deploy, watch and roll back independently by digest.

## Verification
- `services/feature-flags`: `./gradlew test` green locally (JWT negatives, role/audience matrix,
  evaluation fail-closed, audited toggles, contract schema drift) plus container smoke in CI
  (migrate job, readiness/liveness, anonymous evaluation returns 401).
- `services/beauty`: full suite green with the gate stubbed on; gate test proves off →
  `403 feature_disabled` on partner routes while control/public keep working; HTTP provider
  unit test proves blank URL, HTTP errors and unreachable platform all evaluate to off.
- `python scripts/validate_registry.py` and repository `tests/` pass; Architecture Gate green
  on the PR head before merge.
- Deployment evidence (Terraform plan/apply runs, image digest, smoke) is recorded separately
  when the provisioning step happens; merging this ADR-era code claims none of it.

## Amendment 2026-12-29: direction switches
Owner requirement: Home Services and Beauty launch together and each direction is switched on or off on its own.
- Migration V2 seeds `beauty.enabled` and `home_services.enabled` as `true` (as V1 does; an existing value is kept).
  Migrations do not differ per environment; Control decides the state of each environment.
- Exactly these two keys are evaluated without a token, because guests browse the public catalogs. Every other key,
  the listing and the toggles stay authenticated. A new anonymous key needs a change of `PublicFlags`.
- `home-services -> feature-flags` is a second declared dependency. Home Services closes new business only on an
  explicit answer: unconfigured or unreachable before the first answer means open, later outages keep the last
  answer. This differs from Beauty's fail-closed gate so that a flag outage cannot stop the live core direction.
- Flag writes additionally require the caller's subject in `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` (empty means
  nobody): a flag can close a whole direction, and this service has no operator table. Listing stays open to any
  operator. Feature Flags Deploy copies the value from Home Services DEV.
