# ZANGAR Architecture Constitution

Status: foundational requirements; implementation decisions recorded separately in ADRs.

1. Independent Services, Shared Platform. Business domains own their code, data, contracts, tests, artifacts, deployments, rollback and operational lifecycle.
2. Database per service: distinct databases and least-privilege identities, independent migrations; no cross-service SQL, foreign keys or direct database access. Shared physical infrastructure initially is allowed but is a shared failure domain.
3. Integrate through versioned APIs and events. No cross-service business-code imports. Backward-compatible contracts, consumer contract tests and expand-contract migrations are mandatory.
4. Shared identity uses OIDC and local JWT validation where appropriate; authorization remains enforced by each resource owner. Shared platform dependencies must have explicit failure behavior, timeouts and bounded retries.
5. CI selects changed components and affected dependents; releases are independently triggered and scoped. Mandatory security and architecture gates cannot be bypassed. Full regression may run separately.
6. Stateless compute where appropriate; independent resource limits, scaling and connection budgets. Partitioning, replicas and sharding are domain-specific, driven by measured demand. Plan placement by geography and legal/data boundaries.
7. Multi-city and multi-company readiness: distinguish tenant, legal entity, organization and geographic scope; enforce isolation and data ownership.
8. Reliable events use transactional outbox, idempotent consumers and versioned schemas where required. Distributed workflows define compensation and consistency guarantees.
9. Each service owns SLOs, telemetry, backup/restore and incident runbooks. Shared infrastructure risks must be explicit.
10. Four applications: Client, Business, Pro, Control. Maps is independently owned. AI is future scope. Product availability is controlled by backend flags. No KUNDE migration.
11. Team and company separation must be possible without shared database ownership or synchronized releases. Legal separation requires separate review.

12. MASTER_STRATEGY.md is owner-approved as of 2026-12-01: eight business groups, thirteen products, ten target business backends, four apps. Groups, products and deployment units are distinct. Technical platform capabilities are not automatically standalone services. Registries define target ownership, not implementation status.
13. Every agent session must follow the mandatory bootstrap and handoff in AGENTS.md. Strategic changes require owner approval. Development and commercial activation are separate; validate demand early and keep unreleased products disabled.

14. Terraform is mandatory for Render and Neon infrastructure. Environment and state isolation, least privilege, reviewed plans, controlled apply, and secret protection are required. Flyway owns schema migrations; infrastructure changes must not force coordinated application releases.

All verticals charge consumers exactly the agreed price. Only businesses fund ZANGAR commission (ADR 013).
