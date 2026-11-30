# Next task

F01: Constitution and autonomous owner authorization committed.
F02: Proposed registry, dependency validation and dynamic pilot build matrix committed.
F03: Local PostgreSQL fixture, separate database and role provisioning, isolation assertions and CI workflow committed. Execution not verified.
F04: Git diff selection, foundation gate and independent manual container packaging committed. Registry publication, deployment and rollback pending.
F05: Two standalone JDK pilots and experimental Spring Boot/Gradle template committed. Template test and container workflow committed; results not verified.

## Acceptance blockers (in order)
1. Obtain actual GitHub Actions results for Architecture Gate, Spring Template, Database Isolation and Service Package for both pilots. Combined commit status returned no checks; do not infer success.
2. Verify dependency/security baseline and Gradle wrapper. Keep production Flyway migration credentials out of runtime; protect migration history from app writes.
3. Review architecture/domain-boundaries.md and finalize production registry separately from technical pilots. Geography and Feature Flags remain disposable CI fixtures; do not expand or migrate them to production. Select a real business vertical for Spring Boot foundation acceptance and define its contracts, database and tests.
4. Publish immutable service artifacts, deploy and roll back each independently; verify failure isolation and scaling.
5. Integrate required security and architecture checks with branch rules. Evaluate established OIDC and feature flag tooling; define identity and organization contracts before business integration.

No KUNDE migration, product AI or production provisioning. Do not mark foundation accepted until evidence is recorded.
