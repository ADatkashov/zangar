# Next task
Approved strategy: MASTER_STRATEGY.md. Follow AGENTS.md bootstrap.
## Committed, not accepted
F01 Constitution and owner authorization.
F02 Approved 8 groups / 13 products / 10 business backends; service registry d5e7cfd, boundaries cbbb280, validator 79a8e51, tests 367025b. Geography and Feature Flags are fixtures only.
F03 PostgreSQL isolation fixture; 29c162a removes blanket default DML grants; 6f36f92 adds explicit probe grants and denies runtime access to simulated Flyway history.
F04 Selective CI and manual independent container packaging.
F05 JDK fixtures and experimental Spring template.
## Next actions in order
1. Obtain actual Actions evidence for Architecture Gate, Spring Template, Database Isolation and Service Package. Local GitHub DNS unavailable, Docker and Gradle absent; connector workflow query covers PR runs only. No execution verified in latest session. Inspect open PRs and relevant ADRs (previous guessed ADR paths returned 404; locate actual paths).
2. Verify Spring dependency/security baseline, Gradle wrapper and production migration separation. Apply explicit table grants in real migrations and verify actual Flyway history isolation with PostgreSQL.
3. Reconcile remaining ADRs with approved strategy. Select Home Services or another roadmap vertical for technical acceptance, not commercial launch.
4. Verify immutable artifacts, independent deployment/rollback and failure isolation; branch rules and security gates.
5. F06 OIDC and resource authorization, then F07 contracts/events, F08 infrastructure, F09 four apps, F10 acceptance.
No KUNDE migration, AI, production provisioning or paid commitments. Foundation remains unaccepted.

## Infrastructure requirement (owner-approved)
Use Terraform for Render and Neon. Implement reusable modules, DEV plan first, isolated environment/service state as appropriate, GitHub Actions validation/plan/controlled apply, and drift/import procedures. See architecture/standards/infrastructure-standard.md. Provider capabilities, credentials and costs must be verified before provisioning. No apply or paid resources authorized by this requirement alone.
