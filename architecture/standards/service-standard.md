# Service standard

Each service owns its source, build wrapper, Dockerfile, API/event contracts, migrations, tests, deployment manifests, SLOs and runbook. No business-code imports from another service. Shared libraries are versioned artifacts, not shared mutable business models. Runtime configuration and credentials are scoped per service and environment. Releases use immutable digests and service-specific concurrency locks. Readiness must not depend on unrelated services. Define dependency-specific timeouts, failure modes and retry budgets. Each service declares its owner and data classification before production.


Backend baseline: ADR-004 (Spring Boot 4.2.x, Spring Framework 7.1, Java 21). Reference implementation: templates/spring-service.
