# ADR-004: Backend technology baseline (Spring Boot 4.x, Framework 7.x, Java 21)

Status: Accepted (owner decision, 2026-11-30)
Date: 2026-11-30

Context: Spring Boot 3.5.16 (Spring Framework 6.2) left two fixable-only-in-7.x CRITICAL CVEs in spring-webmvc (CVE-2026-47884, CVE-2026-47890) found by Trivy in CI. The owner chose migration to Spring Boot 4.x rather than a suppression.

Decision: Baseline is Spring Boot 4.2.0 (stable, no milestones/RC/SNAPSHOT), Spring Framework 7.1, Spring Security 7.2, Tomcat 11.0.x, Flyway 12.x and Jackson 3 (all via the Boot BOM), Java 21 LTS, Gradle wrapper 8.14.3 (supported by Boot 4), springdoc-openapi 3.2.x, Testcontainers 2.x (via Boot BOM, artifacts `testcontainers-*`). Manual version overrides are not allowed unless a security advisory requires one; each override must name the advisory and be removed once the BOM catches up.
Boot 4 specifics adopted: modular starters (`spring-boot-starter-webmvc`, `-flyway`, `-security-oauth2-resource-server`, `-webmvc-test`, `-security-test`); `tools.jackson.databind.ObjectMapper`; `org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc`.
Verification: template CI (tests, PostgreSQL isolation, container smoke, Trivy CRITICAL gate with no ignore file). Dependency baselines are re-verified on every template change; scanners are never muted to obtain green CI.

Consequences: Services copy the template at a pinned baseline and upgrade independently; no shared runtime library enforces versions. Boot 4.x patch releases must be adopted for security advisories.
