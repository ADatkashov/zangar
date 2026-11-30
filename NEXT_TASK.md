# Next task

- F01: Constitution and owner authorization recorded.
- F02: Proposed service registry and dependency validation are in place. Service ownership contacts and criticality still need to be recorded.
- F03: Database ownership ADR and standard are proposed. Physical isolation awaits runnable services.
- F04: The Architecture Gate validates the registry, runs selector tests, and reports affected components for pull requests and pushes. Manual runs select all components. The foundation gate now checks registry, impact and selected pilot build results. Release workflows remain pending.

- F05: Geography and Feature Flags have standalone Java 21 builds, container recipes and HTTP smoke checks. Their artifacts have been built and smoke-tested locally. Container builds and independent deployment still need verification.

Next: validate independent container packaging, releases and rollback for the two pilots, then continue with F06 identity and security foundation.
