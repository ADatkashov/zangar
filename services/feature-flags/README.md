# Feature Flags platform service

Production feature-flag service (ADR-023, fulfilling ADR-008 point 8). It graduated from the
CI fixture that previously lived in this directory (`src/Main.java` + `build.sh`, removed).

- Own database `zangar_feature_flags` (roles `flags_migrator` / `flags_app`, as in
  `infrastructure/local/database`), own pipeline: `.github/workflows/feature-flags.yml`
  (tests + container smoke) and `feature-flags-image.yml` (signed GHCR image by digest).
- Fail closed: a missing row means the flag is off. Evaluation never creates rows.
- API (`api/openapi.yaml`): `GET /api/v1/feature-flags/{key}` for any authenticated platform
  token; `GET /api/v1/control/feature-flags` and `PUT /api/v1/control/feature-flags/{key}`
  require role `control` **and** audience `zangar-control-api`. Every toggle writes an
  append-only `feature_flag_audit` row in the same transaction.
- First consumer: Beauty. `services/beauty` gates `/api/v1/partner/**` on
  `beauty.partner_cabinet` (seeded `true`) through its HTTP provider; when this service is
  unreachable or the flag is off, partner endpoints answer `403 feature_disabled`.
  Readiness of consuming services must never depend on this service.

Since ADR-024 this service also owns the shard registry in `platform_db` (`docs/database/SHARD_REGISTRY.md`): read-only
Control endpoints under `/api/v1/control/shard-registry` for subjects listed in `ZANGAR_REGISTRY_READERS`, and a
`registry-export` profile that writes a signed per-domain snapshot. It compiles `platform/db-routing`, so the Docker
build context is the repository root: `docker build -f services/feature-flags/Dockerfile .`

Configuration is environment-only (`DB_URL`, `DB_USER`, `DB_PASSWORD`, `OIDC_ISSUER`,
`OIDC_AUDIENCE`, `OIDC_JWK_SET_URI`, `OIDC_ALLOWED_CLIENTS`, `PORT`). The runtime profile
never migrates; use `SPRING_PROFILES_ACTIVE=migrate` with `MIGRATION_USER`/`MIGRATION_PASSWORD`
for the one-shot Flyway job, then `src/main/resources/ops/runtime-grants.sql`.

Not deployed yet: provisioning (Neon database/roles, Render service) is a separate scoped
Terraform step after this code merges.
