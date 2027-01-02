# ADR-024. Multi-domain, geo-sharded database platform

Status: accepted direction (owner request, 2026-12-29); implementation is staged, see `docs/database/CURRENT_STATUS.md`.

## Context
Home Services, Beauty and feature flags already own separate PostgreSQL databases (ADR-001, ADR-002, ADR-023). Global concepts
(people, companies, cities) live inside domain databases. The owner asks for a global `platform_db`, independent domain
databases, geo-sharding by city inside each domain and native partitioning. MASTER_STRATEGY and CONSTITUTION §6 had deferred
sharding until measured demand; DEV holds about 15 MB. The owner's request changes that: the structure is built now, while
data is small and a move is cheap. Physical shards are added only when measurements justify their cost.

## Decision
1. Databases, as listed by the owner: `keycloak` (managed only by Keycloak), `platform_db`, `home_db`, `beauty_db` and, later,
   `analytics_db`. These are logical names; physical names and hosts come from configuration. The feature-flags service keeps
   its own code and pipeline; its tables move into `platform_db` when that database is created, which amends the separate
   database of ADR-023. The same service is then the only one that connects to those tables.
2. Route key is `(business_domain, city_id)` → logical shard → physical shard. Many cities may share a shard. City, shard and
   credentials are never constants in code; the registry stores secret references only.
3. `platform_db` has a single owner. Domain services never connect to it: they consume versioned registry snapshots and keep
   the last known good one (CONSTITUTION §2 stays in force).
4. Split-brain protection is on the shard: a write carrying a stale routing version is rejected by the shard itself.
5. No fallback to another shard or domain, no distributed transactions. Cross-database work uses outbox, inbox and
   reconciliation.
6. Partitioning is monthly RANGE on append-only history only. Tables whose global uniqueness protects money or idempotency
   (`payment_event`, `mkt_event`) and calendar/reservation tables with exclusion constraints are not partitioned.
7. A calendar has one owning shard. A specialist who works in several cities is reserved in that owner, never by eventual
   consistency between shards.
8. Payments stay with the domain that owns the order; `payment_db` is a later decision.

## Amendment 2026-12-29: owner of the shard registry
`services/feature-flags`, already the only service connected to `platform_db`, also owns the registry schema, its
migrations and the signed snapshots; the schema and snapshot format stay in `platform/db-routing`, compiled into the
service. A separate registry service would be a second owner of the same database. Renaming the service is open.

## Alternatives
- One database with schemas per domain: simpler joins, but one failure and one migration lifecycle for everything. Rejected.
- A database per city: isolation, but operations and connection cost grow with every city. Rejected; the logical/physical split
  allows it for one large city.
- Citus or a distributed SQL engine: not available on the current providers without new paid infrastructure.
- Postpone until load exists: cheapest today; a later split would move much more data. Rejected by the owner.

## Consequences
- More moving parts and connections; on one physical server the databases still share a failure domain.
- Existing cross-module foreign keys must be replaced by identifiers and events before any physical split, and city-bound
  rows need an explicit city key. Until then every domain runs as a single shard.
- Production topology and data location need legal review (personal data of Kazakhstan residents) before PROD.
