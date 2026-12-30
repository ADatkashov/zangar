# platform-core

Owner of global data (ADR-025): schema `core` of `platform_db`. Not deployed; everything is off until configured.

| Setting | Meaning |
|---|---|
| `DB_URL`, `DB_USER`, `DB_PASSWORD` | runtime role `platform_core_app` |
| `MIGRATION_USER`, `MIGRATION_PASSWORD` | only for the one-shot job `SPRING_PROFILES_ACTIVE=migrate` |
| `OIDC_ISSUER`, `OIDC_JWK_SET_URI`, `OIDC_AUDIENCE` | Identity; `OIDC_AUDIENCE` is the user audience |
| `ZANGAR_CORE_CLIENTS` | `client=domain,...` service clients; empty accepts nobody |
| `ZANGAR_CORE_REFERENCE_ENABLED` | the reference aggregate, for proving the channel |

Database order: role (`infrastructure/scripts/beauty-bootstrap-role.sql` with `app=platform_core_app`), migration job,
`ops/runtime-grants.sql`, `ops/check-runtime-grants.sql`.

Build and test: `./gradlew test` (Docker); image from the repository root: `docker build -f services/platform-core/Dockerfile .`

## Runbook
- A domain reports dead letters (`zangar_global_outbox_dead`): read `last_error` in its `global_outbox`, fix the cause,
  `requeue`.
- `platform_db` restored from a backup: run `UPDATE core.global_stream SET epoch = gen_random_uuid();` before traffic,
  then have the domains re-append state changed after the backup.
- Rollback: deploy the previous digest; migrations are additive.
