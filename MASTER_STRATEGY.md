# ZANGAR Master Strategy 1.0
Status: approved by owner, 2026-12-01. Greenfield; no KUNDE migration.
Mission: Your City. Your Life. International everyday ecosystem, Almaty first.
## Business and product model
Eight business groups, thirteen products, ten target independently deployable business backends. See business and product registries. Business groups are not legal entities or deployment units. Separate teams, P&L and companies only when justified by economics, regulation and scale.
## Architecture
Independent coarse-grained Spring Boot business backends, each internally modular; Java 21, Spring Boot 4.x / Spring Framework 7.x (ADR-004), Gradle, PostgreSQL, Flutter. Separate databases, roles, migrations, contracts, tests, artifacts, deployment and rollback per backend; shared physical PostgreSQL initially allowed with explicit shared failure risk. No cross-database access or business-code imports. Versioned compatible APIs/events, local JWT validation and resource authorization, outbox/idempotency when needed, expand-contract migrations. Multi-city, country, tenant and legal-entity isolation. Scale independently on measured demand.
Four apps: ZANGAR (consumer), ZANGAR Business, ZANGAR Pro, ZANGAR Control; shared Flutter design, networking, auth, localization and maps SDK. ZANGAR Maps separate project, initially pragmatic open data/provider abstraction, not a full commercial map competitor. AI deferred.
Shared platform capabilities are not automatically microservices: established OIDC, payment provider integration, notifications, organizations, geography reference module, feature flags, object storage, audit, observability, PostgreSQL search initially. Reviews and promotions domain-owned; loyalty later. No universal order, booking or catalog across businesses. No premature Kubernetes, service mesh, sharding, own bank or payment processing. Geography and feature-flags pilots are CI fixtures, not approved production deployments.
## Delivery and launch
Monorepo, independent builds and deployments, affected-component CI including contract consumers, required gates, nightly/manual full regression. Immutable artifacts, independent rollback, real-device acceptance. Do not create empty production services merely to satisfy target topology.
Develop sequentially, keep unreleased products disabled by backend flags; commercial activation separately decided. Validate demand and partner supply during development. The first Production release launches Home Services and Beauty together (owner decision 2026-12-29, below); other verticals do not launch simultaneously with them. Market rankings and profitability remain hypotheses requiring evidence.
Roadmap: Foundation; Services and Auto; Mobility and Logistics; Food and Commerce; Entertainment; Education and Health. Order is a planning baseline, not a market forecast. Fintech, commercial Maps, AI and B2B SaaS future only.
## Governance
This strategy and Constitution govern all sessions. Older proposed architecture documents are subordinate where inconsistent; reconcile them explicitly before implementing. Changes to approved strategic boundaries require owner approval. Routine development and main pushes remain authorized subject to actual permissions and gates. No destructive production operations or paid commitments without separate approval.

## Infrastructure as Code — owner requirement
Render for backend hosting and Neon for PostgreSQL are the initial target providers. Terraform is mandatory for provisioning and managing supported resources, with GitHub Actions validation, plan and controlled apply. Separate environments and state boundaries; independent service deployment and rollback. Flyway owns schema migrations. No paid provisioning without separate approval.


## Decisions 2026-11-30 (owner)
Spring Boot 4.x / Spring Framework 7.x on Java 21 is the backend baseline (ADR-004). Terraform state: ADR-005. OIDC: Keycloak primary, ZITADEL fallback (ADR-006).

Partner-funded monetization follows ADR 013 across all verticals. Default commission is zero.

## Decision 2026-12-29 (owner): first Production release
The first Production release of ZANGAR contains two full business directions at once: Home Services and Beauty. This replaces the earlier "no simultaneous commercial launch" line.
- Both are priority P0. Beauty is not a secondary or experimental direction.
- Beauty is completed in all four apps and its backend.
- Each direction deploys, scales and rolls back independently, and each has its own feature flag to switch it on or off.
- Both become available to users together, only after every mandatory Production Readiness check has passed (`docs/beauty/PRODUCTION_READINESS.md`, gates G2 and G3).
- Unchanged: separate services and databases, no unapproved paid resources, PROD operations need separate permission.
