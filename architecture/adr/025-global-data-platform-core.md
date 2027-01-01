# ADR-025. Global data: platform-core, the event channel and projections

Status: accepted (owner, 2026-12-30: six decisions on the global database architecture). Implementation is staged; the
code is merged and off by default; on DEV platform-core is deployed and the identity and trust channel is on since
2027-01-01, PROD has neither. Amends ADR-024 points 3 and 5 and its
2026-12-29 amendment; supersedes the open questions of `docs/database/GLOBAL_COPY.md`.

## Decisions accepted by the owner
1. One global identity for users and operators; domain roles stay in the domains. Device and notification conflicts are
   resolved deterministically and never lose a consent or an opt-out: a withdrawal or opt-out always wins over an older
   or ambiguous opt-in.
2. Hybrid access to global data: platform API, transactional outbox and inbox, local projections, snapshot recovery.
3. A separate `platform-core` service owns global data. `feature-flags` is not widened into a user service.
4. Global City Registry: RU/KK/EN names, regions, geography, time zones, integrated with geo-sharding.
5. Global Company Identity: one company may work in several verticals with independent domain profiles and data.
6. Central Security & Trust: events commit locally in the domain transaction and reach the central audit asynchronously.

## platform_db, platform-core and the shard registry
`platform_db` gets two owners of disjoint schemas, with separate migrator-run histories and runtime roles:

| Schema | Owner | Contents | Flyway history | Runtime role |
|---|---|---|---|---|
| `public` | `feature-flags` (unchanged) | flags, shard registry, `global_entity_copy` | `flyway_schema_history`, `flyway_history_platform` | `flags_app` |
| `core` | `platform-core` | global data and the event channel | `flyway_history_global`, `flyway_schema_history` (in `core`) | `platform_core_app` |

Neither runtime role has any privilege on the other schema. This replaces the ADR-024 statement that feature-flags is the
only service connected to `platform_db`. The shard registry does not move now: it works, and moving it would change a
deployed contract for no behaviour. A later move to platform-core needs its own decision.

The registry table `public.city` is a routing reference; the City Registry in `core` is the source of the directory
(names, regions, geography, time zones). Both use the same UUID (`city_id_of(slug)`), so no mapping table is needed. A
city is created in platform-core first; adding it to the shard registry stays an operator step.

Domain services never connect to `platform_db`. No credential is shared between services.

## Service authentication
The existing Identity is the only issuer (ADR-006/007). Each domain service gets its own confidential client with the
client credentials grant and audience `zangar-platform-core` (`platform/identity/README.md`, "Service account").
platform-core validates signature, issuer, expiry and audience locally, then maps the token's `azp` to a domain with
`ZANGAR_CORE_CLIENTS` (`client=domain` pairs; empty by default, so nobody is accepted). The domain is taken from the
token, never from the request body. User tokens (audience `zangar-api`) are refused on `/internal/**`; service tokens are
refused elsewhere. Creating the realm clients and their secrets is a separate, owner-gated Identity change.

## The channel (`platform/global-data`)
Transport is HTTPS between services; there is no broker.

| Direction | Mechanism | Endpoint |
|---|---|---|
| domain to platform | `global_outbox` in the domain transaction, relay, `global_inbox` | `POST /internal/v1/events` |
| platform to domain | `global_state` per stream, pulled by the consumer | `GET /internal/v1/streams/{stream}/changes` |
| recovery | the same state read from the start | `GET /internal/v1/streams/{stream}/snapshot` |

The library has its own tables instead of reusing the shard tables `event_outbox`/`event_inbox` of
`platform/db-routing`: those exist only where shard migrations run, are fenced by city ownership (a global change must
not be refused because a city is moving) and carry no versions.

**Envelope.** `eventId, source, type, schemaVersion, aggregateType, aggregateId, version, occurredAt, cityId, deleted,
payload` (at most 64 KiB; a batch at most 100). `type` is `<module>.<aggregate>.<verb>`. Adding an optional field keeps
`schemaVersion`; receivers ignore unknown fields. A breaking change raises it: the receiver is deployed first. A newer
version than the receiver knows is refused (inbound, retried) or stops the stream without advancing (consumer).

**Ordering.** Versions order changes of one aggregate. `STATE` events carry the whole state: an older version is
dropped. `FACT` events (audit, consent, commands) are all applied in any order, so their handlers must be commutative.
Producer versions are allocated under a row lock and never fall below the clock in milliseconds, which keeps them rising
after a database restore or a shard move. Stream positions are allocated under the stream's row lock, so they become
visible in commit order and a reader never skips one.

**Idempotency.** Inbound: `(source, eventId)` is applied once, in one transaction with the handler's writes; the same id
with different content is refused. Outbound: a state at or below the held version changes nothing.

**Retries and dead letters.** At least once delivery. Rows are leased, no transaction spans a call. Transport failures
back off exponentially and are retried for ever. A refusal by the platform counts an attempt; a permanent one, or the
last allowed attempt, makes a dead letter that keeps its payload until `requeue` or erasure.

**Snapshot recovery and resync.** A consumer re-reads the stream from position 0, takes the platform as truth, then
removes what the platform no longer has; the projection is repaired in place and a crash resumes where it stopped. It
starts on `resync()`, when the head is behind the cursor, or when the stream epoch changes. After restoring
`platform_db` from a backup the operator must run `StateStreams.rotateEpochs()` (or `UPDATE core.global_stream SET epoch
= gen_random_uuid()`). Domain to platform resync: the domain appends the current state again. Events accepted by the
platform after its backup was taken are lost from it and must be re-appended by their domains; delivered outbox rows
keep no payload, so this cannot be done from the outbox.

**Erasures after a restore.** A backup taken before a deletion brings the person back, and the platform cannot tell.
Home and Beauty therefore keep the pseudonymous account id of every erasure carried out (`global_erasure_log`) and send
`identity.account.erased` again for the rows an operator marks with SQL, the same way a resync is asked for. The steps,
including the epoch rotation and the reset of already sent answers, are in the platform-core README, "Restore". The logs
have no retention period yet (needed only as long as the oldest restorable backup), and a domain database restored from
its own backup loses newer rows.

**Personal data.** Delivered outbox rows keep no payload; inbox rows keep identifiers and a digest; the feed is the
current state only, with no history; erasure replaces the state with an empty tombstone, which consumers apply. Logs and
metrics carry types, ids and error classes, never payloads. A consumer that was offline longer than any backup retention
still receives tombstones, because they are kept.

**Metrics.** `zangar.global.outbox.pending|dead|oldest.seconds`, `zangar.global.relay{result}`,
`zangar.global.inbound{source,type,result}`, `zangar.global.projection.lag{stream}` (with several shards Home adds `shard`).

## Rollback
Everything is opt-in; Home Services is wired behind switches that are off by default. Turning a domain integration off stops the relay (rows wait in the
outbox) and the sync (the projection goes stale); the domain tables remain the source of truth until a cutover. platform-core
can be rolled back by digest; `DROP SCHEMA core CASCADE` removes its data without touching `public`. A cutover of any
table needs its own expand, backfill, reconcile, switch, contract plan and owner approval for PROD.

## Ownership of the platform-bound tables
`architecture/database/table-ownership.yaml` marks 33 tables for `platform_db`. Until its cutover each stays owned and
written by its current service.

| Module of platform-core | Tables today | Notes |
|---|---|---|
| identity | Home: `user_profile`, `user_address`, `user_avatar`, `account_deletion_request`, `control_operator`, `mkt_consent`, `mkt_consent_event`, `mkt_delivery_pref`, `notification_device`, `notification_preference`; Beauty: `control_operator`, `notification_device`, `notification_preference` | one subject, roles stay in domains |
| cities | Home: `city`, `vertical`, `vertical_city`, `platform_maintenance` | |
| companies | Home: `business_application`, `business_application_event`; plus the split of `partner`, `partner_member` of both domains | domain profiles keep their ids |
| trust | Home: `security_event`, `security_incident`, `security_incident_event`, `fraud_case`, `fraud_case_event`, `risk_rule`, `risk_signal` | `security_event` is still written on the shard that served the action |
| not moved in stage 5 | Home CRM: `mkt_competitor`, `mkt_market_observation`, `mkt_partner_lead`, `mkt_partner_stage_event`, `mkt_partner_contact_event` | no owner decision covers marketing CRM |
| feature-flags (`public`, unchanged) | `feature_flag`, `feature_flag_audit` | |

#1094 (merged) added `mkt_audience_consent`, `mkt_audience_member`, `mkt_audience_delivery_pref` and an `audience` column
(CLIENT, PRO, BUSINESS) on `mkt_consent_event`, `mkt_push_send` and `mkt_segment`, and lists the three tables as
platform-bound. They belong to the identity module, and the count is 36. Home reports consents and delivery preferences
of all three audiences and applies the platform's restrictions to each on its own. `mkt_audience_member` is not reported
and nothing feeds it: a feed from the services that own those people (Beauty) needs its own decision.

## Central Security & Trust (trust module)
Events. A domain queues `trust.security_event.recorded` (`FACT`) beside each row of its own journal, in that
transaction but in a savepoint of its own: the local record never depends on the channel, and a queueing failure is
counted (`zangar.trust.forward.failed`). The event's `aggregateId` names the journal row (shard, id, time), so the same
row is held once however often it is sent. platform-core keeps only the listed fields, records source domain and shard,
and drops an optional field that does not have its expected shape.

Erasure. The domain that erases an account sends `trust.subject.erased`. The audit replaces the subject, as actor and as
resource, with a random pseudonym, also in events that arrive afterwards, and keeps a SHA-256 digest of the subject for
that purpose only. The domain's own append-only journal is not rewritten; its retention is a separate open point.

Retention. `ZANGAR_CORE_TRUST_RETENTION_DAYS`, 0 by default (keep): no period has been decided. The database refuses to
remove a record younger than 30 days.

Reading. Control audience, `control` role and a subject listed in `ZANGAR_CORE_TRUST_READERS` (empty: nobody). Operator
roles live in the domain databases until the identity module owns operators; it then replaces the `SecurityReaders` bean.
The identity module's operator records do not feed it: which roles may read the audit has not been decided.

Not moved: incidents, fraud cases and risk rules stay in Home with their Control API.

Home and Beauty are wired (off by default, `ZANGAR_GLOBAL_ENABLED`, which alone carries only audit events; identity,
companies and cities have their own switches in both). Unlike the general rule below, Home creates the channel tables
in its own history (`V120`), so that the migration job, shards and drills need no second location; a test keeps them
equal to the library's. A later library migration is copied into a new Home version the same way. Beauty does the same in `V40` and reads the `cities` and `identity-beauty`
streams, each under its own switch (`services/beauty/README.md`, "Global data channel").

## Rules for consent and notification data (identity module)
- A consent is identified by `(subject, audience, channel, purpose)`. Client consent stays in
  `mkt_consent`/`mkt_consent_event`/`mkt_delivery_pref`; Pro and Business audiences in `mkt_audience_consent`,
  `mkt_consent_event` (`audience`) and `mkt_audience_delivery_pref`.
- A withdrawal is propagated per audience; it never silently withdraws another audience, and no merge of one audience
  grants another.
- Disabling push (`notification_preference`) also stops marketing push, whatever the marketing consent says.
- Merging copies: the result is opted in only if the latest unambiguous act is an opt-in. A withdrawal or opt-out wins
  over an older one, over an equal timestamp and over a row without a time. Last-writer-wins by arrival is not allowed:
  consent changes are `FACT` events merged with this rule, and the history is kept.
- Quiet hours and the weekly limit (`delivery`): the platform publishes the latest preference per audience. A domain
  applies it only to narrow its own: Home waits out its own window and the published one together, until the person
  chooses a window there again, per audience. Home is the only domain with quiet hours; Beauty has none and sends no
  marketing.
- Devices: key `(app, installation_id)`, token unique; the registration seen last wins the token, and losing a device
  never loses a preference or a consent, which belong to the subject.
- Erasure publishes tombstones and calls `Outbox.erase` in the domain. Retention periods and the erasure process must be
  implemented and verified before personal data is copied; `globalCopy --include-personal` stays unused on real data.
- One domain's deletion request does not erase a person. The module waits for every required domain to have purged or
  cleared them, and stays pending while a domain refuses or one that has not purged holds an operator role or company
  membership. The pending state is explicit (table, gauges, an `erasure` aggregate). Home and Beauty each answer when
  their identity switch is on. A domain must not disable the shared Identity sign-in before the account tombstone.
  Home waits for it with the switch on; with the switch off it still disables the sign-in after checking only its own
  roles (`services/home-services/README.md`).
- Data minimisation: one stream per domain (`identity-home`, `identity-beauty`), each readable only by it. A domain gets
  the profile, its own role, its own addresses and its registered devices for people it has to do with; for anyone else
  only withdrawals, opt-outs, message limits, pending deletions and erasures (details in the service README).

## Delivery plan and module boundaries
Each module is a package `com.zangar.platformcore.<module>` that contributes beans; none of them edits the channel, the
security configuration or another module.

| Module | Adds | Migration version |
|---|---|---|
| foundation (this increment) | channel, service, `reference` module | V1 |
| cities | city registry, `cities` stream, control API | V10 |
| companies | company identity, membership, `companies` stream | V20 |
| identity | users, operators, consents, devices, erasure and retention | V30 |
| trust | central audit (`FACT` events), incidents | V40 |
| domain integration | relay and sync wiring in Home and Beauty, projections, realm clients | domain versions |
| migration rehearsal | backfill and reconciliation on an isolated DEV copy, agreed with the database agent | none |

A module adds: `InboundHandler` beans (one per inbound type), a `StreamDefinition` bean (name and reading domains),
publications through `StateStreams` inside its own transaction, controllers under `/api/v1/**` (user token) or
`/api/v1/control/**` (control audience), its tables in its own migration and in `table-ownership.yaml`. The base grants
give `SELECT, INSERT, UPDATE` on every table of `core`; a module that needs `DELETE` adds it to
`ops/runtime-grants.sql` and the check. Versions must be above what is on `main` when merging: merge in the order of the
numbers or renumber before merge.

A domain adds: the library's `domain` migration location with history `flyway_history_global` (and, with several shards,
runs relay and sync per shard), `Outbox` in business transactions, an `OutboxRelay` and one `ProjectionSync` per stream
on a schedule, `HttpPlatform` with `ClientCredentialsToken`. It classifies the library tables in its city-move catalog.

## Alternatives
- Domains read `platform_db` directly: couples schemas and credentials, breaks CONSTITUTION §2. Rejected.
- Synchronous platform API only: every domain request would depend on platform-core. Rejected for reads that must survive
  its outage; still the way for writes the user waits for.
- A message broker: a new paid component without a measured need. Rejected; the envelope does not depend on HTTP.
- An append-only feed with payload history: erasure would have to rewrite it, and state consumers need only the latest.
  Rejected.

## Consequences
One more service and database role; global reads in domains are eventually consistent; writes of one stream are
serialised, which fits low-volume reference and identity data but not high-volume facts (those are inbound `FACT` events
and are not published as a stream). Deployment, Neon role and Render service are separate, owner-approved Terraform steps.
