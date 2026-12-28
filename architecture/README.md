# Architecture Foundation

The constitution defines invariants. ADRs must record context, alternatives, decisions, consequences and verification. Proposed technologies are not accepted merely by appearing in a roadmap.

## Foundation sequence
F01 Constitution and agent policy; F02 domain registry and dependency graph; F03 data ownership and placement; F04 selective CI/CD; F05 service template and architecture tests; F06 identity and security; F07 events and contracts; F08 infrastructure; F09 four application shells; F10 quality gate and isolation acceptance tests.

## Acceptance
Demonstrate two independently deployable services, isolated databases, compatible contracts, selective CI, scoped rollback and failure isolation before expanding the product portfolio.

## Service template pilot

`services/geography` is a bootstrap service for
F05. Its directory contains a standalone Java 21 build and container recipe.
The pilot exercises packaging, HTTP startup and independent CI selection.
Product APIs, persistence and deployments are later foundation work.

`services/feature-flags` graduated from this pilot to a production platform
service (ADR-023): a Spring Boot own-pipeline service with its own database,
contract and workflows, no longer built by the pilot `build.sh` path.

From the repository root, build and check either service:

```sh
sh services/geography/build.sh
python scripts/smoke_service.py geography services/geography/build/service.jar
PORT=8080 java -jar services/geography/build/service.jar
```

The health endpoint is `GET /healthz`. Set a distinct `PORT` per process when
running both locally. To build a container, use the service directory as its
build context, for example `docker build -t zangar-geography services/geography`.

Architecture Gate builds only runnable pilot services selected by the impact job.
The `foundation-gate` job checks the registry, impact and selected build results.

Mobile platform capabilities (permissions, plugins, native code, shared mobile packages, iOS foundation): see docs/mobile/ZANGAR_NATIVE_MOBILE_EXPERIENCE_PLAN.md and docs/mobile/NATIVE_CAPABILITIES_MATRIX.md. Proposed, not an ADR; any new shared package or native-code architecture needs an ADR first.
