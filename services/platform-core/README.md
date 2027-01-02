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
| `ZANGAR_CORE_IDENTITY_ENABLED` | the identity module (personal data); off by default |
| `ZANGAR_CORE_TRUST_ENABLED` | central security audit and its Control API |
| `ZANGAR_CORE_TRUST_READERS` | Identity subjects of the operators who may read the audit; empty means nobody |
| `ZANGAR_CORE_TRUST_RETENTION_DAYS` | `0` (default) keeps every record, otherwise at least 30 |

Database order: role (`infrastructure/scripts/beauty-bootstrap-role.sql` with `app=platform_core_app`), migration job,
`ops/runtime-grants.sql`, `ops/check-runtime-grants.sql`.

Delivery (DEV, each step manual, main only): **Platform Core Image** (signed, on push to `main`) → Terraform Plan with
`platform_core_free` and Apply (owner approval; creates `zangar-dev-platform-core`, plan free) → **Platform Core DB**
`mode=rotate` → **Platform Core Deploy**. Before the service exists, the database steps can be rehearsed on a Neon branch of
`zangar-platform-dev` (`mode=verify`, `neon_branch_id`). The free instance hours are shared by the whole Render workspace
(750 a month), so one more service can suspend others; check the usage before the Apply. Every module stays off after the
deploy until its setting above is set.

Build and test: `./gradlew test` (Docker); image from the repository root: `docker build -f services/platform-core/Dockerfile .`

DEV: **Identity Realm Apply** (creates the clients `zangar-svc-home` and `zangar-svc-beauty`), then the manual workflow
**Global Channel DEV** (`status` reads; `on` and `off` need the owner's permission). It switches trust and identity only,
not cities or companies. Home then backfills its existing people by itself (services/home-services/README.md); Beauty
sends new activity only, until its backfill generation is raised. While the channel is on, the domains poll platform-core every few seconds, so it stays
awake whenever one of them is, and uses the shared free instance hours.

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
- `platform_db` restored from a backup: see "Restore" under "Identity module". Without that module, run
  `UPDATE core.global_stream SET epoch = gen_random_uuid();` before traffic, then have the domains re-append state
  changed after the backup.
- Rollback: deploy the previous digest; migrations are additive.

## Identity module
Package `identity`, migration V30. Home and Beauty are wired to it, both off by default; it must stay off on real data
until the owner approves switching it on.

**Events** (source `home` or `beauty`, payload version 1, unknown fields ignored). State events
`identity.{profile,address,operator,device,delivery_pref}.state` carry `subject`, `changedAt` (the row's own time, never
the time of sending) and the fields in `RecordParser`; aggregate ids: subject, address uuid, subject, `app:installationId`,
`subject:audience`. Facts: `identity.consent.recorded` (`subject, audience, channel, allowed, actAt?`),
`identity.preference.recorded` (`subject, app, setting, allowed, actAt?`; `details` allowed = details shown),
`identity.account.erased`, `identity.erasure.cleared`, `identity.erasure.acknowledged` (`subject`) and
`identity.erasure.blocked` (`subject, reason` as a lower-case code). Send `actAt` with a permission only when the
person made that act: a permission without it never overrides a restriction.

**Streams** `identity-home` and `identity-beauty`, each readable only by its domain. Aggregates `account`, `address`
(`source:id`), `device` and `erasure`. A tombstone of `account` means: erase that person.

| A domain receives | When |
|---|---|
| merged profile (storage key only from its own file), its own operator role, merged settings | it has reported a record or act of that person |
| restrictions only: withdrawals, opt-outs, message limits | every other case |
| addresses | only those it reported |
| a device registration | it registered that installation for that person |
| `erasure` `{subject, state: PENDING}` and the `account` tombstone | always, every domain |

**Deletion.** `identity.account.erased` says "purged here, delete everywhere". It is carried out only when every domain in
`ZANGAR_CORE_IDENTITY_ERASURE_DOMAINS` (default `home,beauty`) has sent it or `cleared`, none has a newer `blocked`, and
no domain that has not purged holds an active operator role or (companies module on) a company membership. Until then it
is pending: `core.identity_erasure_request` (`waiting_for`, `blocked_by`), the `erasure` aggregate, and the gauges
`zangar.identity.erasure.pending` / `.blocked`. A domain that reads the aggregate answers `cleared` or `blocked`; obstacles
that end without an identity event are picked up by the periodic job. A deletion stays pending while a required domain
has its channel off or is down. A domain must not disable the shared Identity sign-in before
the platform's account tombstone.

**Retention** (`ZANGAR_CORE_IDENTITY_RETENTION_*`, ISO-8601, at least a day; job every `INTERVAL`, default `PT1H`).
The legal periods are not decided; these are technical defaults.

| Data | Setting | Default |
|---|---|---|
| Personal rows of the stage 5 staging copy `global_entity_copy` | `PERSONAL_COPY` | `P30D` |
| Device removal markers | `REMOVED_RECORDS` | `P30D` |
| Pseudonymised consent history of erased accounts | `CONSENT_EVIDENCE` | kept until set |
| Erasure markers and account tombstones (pseudonymous) | none | kept, they stop a person from returning |
| Profiles, addresses, devices, consents of live accounts | none | kept while the domain keeps them |

The copy is cleaned only while the module is on. After an erasure the account id remains in the tombstone and in the
channel's `global_source_version`; the inbox keeps a digest of each event.

**Operate.** `zangar.identity.erasure.unacknowledged` counts executed erasures a required domain has not confirmed; `zangar.identity.erasure.residual` must be zero. Reconcile with
`/internal/v1/identity/reconciliation/*`.

**Restore** of `platform_db`. A backup taken before a deletion still holds the person, and the platform cannot know
it was erased later. Each domain keeps the pseudonymous account ids of the erasures carried out there
(`global_erasure_log`, never names or contacts) and sends them again on request. Until step 5 is clean, treat the
restored data as containing erased people: do not import from it, copy it or serve it to anyone.

1. Restore the database and start platform-core with the identity module on and the same
   `ZANGAR_CORE_IDENTITY_ERASURE_DOMAINS`.
2. On `platform_db`: `UPDATE core.global_stream SET epoch = gen_random_uuid();`
3. Each domain in the list runs with its channel and identity switch on. On its database (the primary shard):

       UPDATE global_erasure SET answer = NULL;  -- answers to pending deletions are sent again
       UPDATE global_erasure_log SET replay = true
        WHERE erased_at >= TIMESTAMPTZ '<time of the backup>' - INTERVAL '1 day'
           OR subject IN (SELECT subject FROM global_erasure);

   Leaving out the `WHERE` replays everything, which is also safe. The domain queues `identity.account.erased` for the
   marked rows and unmarks them in one transaction; running the statements again changes nothing on the platform.
4. An erasure executes only when every required domain has answered. A domain without the person answers a pending
   one by itself. Acknowledgements that arrived before their erasure was replayed are retried; `requeue` any that
   became dead letters.
5. Check: no `replay` row left and `global_erasure` empty in the domains (unless a deletion really is pending);
   `core.identity_erasure_request` holds no replayed subject; `zangar.identity.erasure.residual` and `.unacknowledged`
   are 0.
6. Have the domains re-append current state (Home: `DELETE FROM global_backfill;`; Beauty: raise the backfill
   generation).

A replayed erasure is final: an account id the platform erased stays erased, even if its sign-in was re-enabled by hand.
The logs are kept without limit; they are needed only as long as the oldest backup that could be restored (retention is
an owner decision). Not covered: a domain database restored from its own backup also loses newer log rows.
`scripts/global-channel-e2e.py` runs steps 1-3 and 5 after a real `pg_restore`.

**Rollback.** Switch the module off: events are refused as retryable and become dead letters after the relay's attempts
(`requeue` later); the domain tables remain the source of truth. To remove its data, drop the `identity_*` tables and
functions of schema `core` and delete the `identity-%` rows of `global_state` and `global_stream`; the next migration run
needs V30 removed from `flyway_schema_history`.

## Central security audit (module `trust`)
Inbound `FACT` types from `home` and `beauty`: `trust.security_event.recorded` (payload `shard, type, actor, actorRole,
action, resourceType, resourceId, correlationId, result, reasonCode, severity`; `aggregateId` is the row of the domain's
own journal, so the same row is held once) and `trust.subject.erased` (`subject`). Only these fields are read; an
optional field of an unexpected shape is dropped, a required one refuses the event.

Erasure replaces the subject, as actor and as resource, with one random `erased:<uuid>` pseudonym, also in events that
arrive later; only a SHA-256 digest of the subject is kept. The domains' own `security_event` journals are not rewritten.

Control: `GET /api/v1/control/security/audit/events` and `/summary`, for a token with the Control audience and the
`control` role whose subject is a listed reader. Records are removed only by retention.

Sender side (Home and Beauty, see their READMEs; `ZANGAR_GLOBAL_ENABLED` alone sends only audit events): `ZANGAR_GLOBAL_ENABLED`, `ZANGAR_PLATFORM_CORE_URL`, `ZANGAR_GLOBAL_TOKEN_URL`,
`ZANGAR_GLOBAL_CLIENT_ID`, `ZANGAR_GLOBAL_CLIENT_SECRET`, `ZANGAR_GLOBAL_RELAY_INTERVAL`. Enable platform-core's
`trust` module first: an unknown type is retried ten times and then becomes a dead letter.
