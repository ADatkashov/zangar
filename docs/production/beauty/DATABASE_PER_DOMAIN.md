# Database per domain

Extends ADR-002. No cross-database query, foreign key or shared role. Domains talk through APIs and events.

| Database | Placement (DEV) | State |
|---|---|---|
| `keycloak` | Neon project `zangar-identity-dev` | exists |
| `zangar_home_services` | Neon project `zangar-dev` | exists, untouched |
| `zangar_beauty` | own Neon project `zangar-beauty-dev` (Free) | created 2026-12-28; no schema yet |
| `zangar_platform` | own project when the platform service exists | not created |

## Beauty against the requirement

| Requirement | State |
|---|---|
| Own database, DataSource, pool, Flyway history, transaction manager | in `services/beauty` |
| Own credentials | Terraform role; the least-privilege runtime role comes from `neon-bootstrap.sql` |
| Independent restore | Neon point-in-time restore per project (6 h window); restore drill not done |
| Independent monitoring | Prometheus endpoint per service, per-project Neon metrics; no dashboards or alerts |
| Independent scaling, moving to another server | separate project and `DB_URL` only |
| Atomic booking | one transaction in the Beauty database, exclusion constraints |
| Partitioning, sharding by city | not done; the foreign keys to `appointment_request(id)` and the GiST constraints must be reworked first |
| Outbox and idempotent consumers for domain events | missing (`notification_outbox` only delivers push) |

## Platform data today

Cities, vertical availability, user profiles, operators and audit live in the Home Services database. Beauty keeps its own
partner and specialist tables and a free-text city slug. One company working in both domains is two unrelated rows.

## Transition, without moving working data

1. Now: Beauty in its own project. Nothing moves out of Home Services.
2. ADR and registry entry for a platform service owning organization, organization-to-domain link and event inbox. It starts
   empty. Users stay in Keycloak.
3. New Beauty partners get a nullable `organization_id` (no foreign key). Existing Home Services partners are linked one at a
   time, only when a company joins both domains, with an explicit Control confirmation. Never matched by name.
4. Domain outbox and idempotent inbox with a versioned event contract.
5. City and vertical ownership move later: publish, shadow read, switch; Home Services tables stay until verified.
6. Control combined analytics: each domain API first, projections in the platform service when queries need them.

Each step is expand-only and reversible. Production is not touched without a separate permission.
