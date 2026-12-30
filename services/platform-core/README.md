# platform-core

Owner of global data (ADR-025): schema `core` of `platform_db`. Not deployed; everything is off until configured.

| Setting | Meaning |
|---|---|
| `DB_URL`, `DB_USER`, `DB_PASSWORD` | runtime role `platform_core_app` |
| `MIGRATION_USER`, `MIGRATION_PASSWORD` | only for the one-shot job `SPRING_PROFILES_ACTIVE=migrate` |
| `OIDC_ISSUER`, `OIDC_JWK_SET_URI`, `OIDC_AUDIENCE` | Identity; `OIDC_AUDIENCE` is the user audience |
| `ZANGAR_CORE_CLIENTS` | `client=domain,...` service clients; empty accepts nobody |
| `ZANGAR_CORE_REFERENCE_ENABLED` | the reference aggregate, for proving the channel |
| `ZANGAR_CORE_CITIES_ENABLED`, `ZANGAR_CORE_CITY_ADMINS` | city registry; subjects that may change it |
| `ZANGAR_CORE_COMPANIES_ENABLED`, `ZANGAR_CORE_COMPANY_ADMINS` | company identity; subjects that may use it |

Database order: role (`infrastructure/scripts/beauty-bootstrap-role.sql` with `app=platform_core_app`), migration job,
`ops/runtime-grants.sql`, `ops/check-runtime-grants.sql`.

Build and test: `./gradlew test` (Docker); image from the repository root: `docker build -f services/platform-core/Dockerfile .`

## Cities and companies
Both are off by default. The control API needs role `control`; an empty admin list lets nobody change anything.
- Cities (`cities` stream): RU/KK/EN names, region, center and bounds, time zone. The id is the one of the domains and
  the shard registry. Adding a city to the shard registry stays an operator step; `public.city` is not touched.
- Companies (`companies` stream: status, name, profile ids): a domain `partner` is a profile with its id unchanged;
  each gets its own company. Only an explicit, audited link (with a reason, no personal data in it) joins profiles.
  Domains report a profile as `companies.profile.changed` (aggregate `company_profile`, id = partner id, payload
  `name, citySlug, active, members`); a tombstone erases it for good.

### Backfill
1. Export on the domain database with `src/main/resources/import/*.sql` (read-only; company files hold personal data:
   delete them afterwards). Do not import real personal data before retention and erasure are approved (ADR-025).
2. `POST /api/v1/control/{city,company}-imports`: nothing is written unless count and checksum match and the stored
   rows read back equal. Repeating it changes nothing.
3. `.../verify` reports missing and differing rows; `.../{importId}/rollback` restores what the batch replaced, leaving
   rows changed or confirmed by their owner since.

## Runbook
- A domain reports dead letters (`zangar_global_outbox_dead`): read `last_error` in its `global_outbox`, fix the cause,
  `requeue`.
- `platform_db` restored from a backup: run `UPDATE core.global_stream SET epoch = gen_random_uuid();` before traffic,
  then have the domains re-append state changed after the backup.
- Rollback: deploy the previous digest; migrations are additive.
