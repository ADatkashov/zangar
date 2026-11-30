# Next task

- F01: Constitution and owner authorization recorded.
- F02: Proposed service registry and dependency validation are in place. Service ownership contacts and criticality still need to be recorded.
- F03: Database ownership ADR and standard are proposed. Physical isolation awaits runnable services.
- F04: The Architecture Gate validates the registry, runs selector tests, and reports affected components for pull requests and pushes. Manual runs select all components. Component builds, release workflows and their required gate remain pending.

Next: F05 — introduce a runnable service template and verify two services can build independently. Then connect the affected-component output to real builds and validate independent releases and rollback.
