# platform-core

Owner of global data (ADR-025): schema `core` of `platform_db`. Not deployed; everything is off until configured.

| Setting | Meaning |
|---|---|
| `DB_URL`, `DB_USER`, `DB_PASSWORD` | runtime role `platform_core_app` |
| `MIGRATION_USER`, `MIGRATION_PASSWORD` | only for the one-shot job `SPRING_PROFILES_ACTIVE=migrate` |
| `OIDC_ISSUER`, `OIDC_JWK_SET_URI`, `OIDC_AUDIENCE` | Identity; `OIDC_AUDIENCE` is the user audience |
| `ZANGAR_CORE_CLIENTS` | `client=domain,...` service clients; empty accepts nobody |
| `ZANGAR_CORE_REFERENCE_ENABLED` | the reference aggregate, for proving the channel |
| `ZANGAR_CORE_TRUST_ENABLED` | central security audit and its Control API |
| `ZANGAR_CORE_TRUST_READERS` | Identity subjects of the operators who may read the audit; empty means nobody |
| `ZANGAR_CORE_TRUST_RETENTION_DAYS` | `0` (default) keeps every record, otherwise at least 30 |

Database order: role (`infrastructure/scripts/beauty-bootstrap-role.sql` with `app=platform_core_app`), migration job,
`ops/runtime-grants.sql`, `ops/check-runtime-grants.sql`.

Build and test: `./gradlew test` (Docker); image from the repository root: `docker build -f services/platform-core/Dockerfile .`

## Runbook
- A domain reports dead letters (`zangar_global_outbox_dead`): read `last_error` in its `global_outbox`, fix the cause,
  `requeue`.
- `platform_db` restored from a backup: run `UPDATE core.global_stream SET epoch = gen_random_uuid();` before traffic,
  then have the domains re-append state changed after the backup.
- Rollback: deploy the previous digest; migrations are additive.

## Central security audit (module `trust`)
Inbound `FACT` types from `home` and `beauty`: `trust.security_event.recorded` (payload `shard, type, actor, actorRole,
action, resourceType, resourceId, correlationId, result, reasonCode, severity`; `aggregateId` is the row of the domain's
own journal, so the same row is held once) and `trust.subject.erased` (`subject`). Only these fields are read; an
optional field of an unexpected shape is dropped, a required one refuses the event.

Erasure replaces the subject, as actor and as resource, with one random `erased:<uuid>` pseudonym, also in events that
arrive later; only a SHA-256 digest of the subject is kept. The domains' own `security_event` journals are not rewritten.

Control: `GET /api/v1/control/security/audit/events` and `/summary`, for a token with the Control audience and the
`control` role whose subject is a listed reader. Records are removed only by retention.

Sender side (Home): `ZANGAR_GLOBAL_ENABLED`, `ZANGAR_PLATFORM_CORE_URL`, `ZANGAR_GLOBAL_TOKEN_URL`,
`ZANGAR_GLOBAL_CLIENT_ID`, `ZANGAR_GLOBAL_CLIENT_SECRET`, `ZANGAR_GLOBAL_RELAY_INTERVAL`. Enable platform-core's
`trust` module first: an unknown type is retried ten times and then becomes a dead letter.
