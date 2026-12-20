# ZANGAR refactoring sequence

Work from current main per PR. Record the base, affected tests, before/after metrics,
review threads and exact head CI before squash. Recheck main after merge.

| Wave | Boundary and regression evidence |
| --- | --- |
| R0 | Inventory tracked files, syntax metrics, import graph, test and coverage gaps |
| R1 | Compare each change to its base in Architecture Gate, test failure paths |
| R2 | Home Services booking reads, events, photos, estimates, scheduling, assignments and transitions. Preserve the caller transaction, tenant checks, lock order, SQL and replay behaviour. Run PostgreSQL, Flyway, contract, RBAC and isolation suites |
| R3 | Separate provider callbacks, confirmation, refunds and ledger reads. Check replay, rounding, ADR 013 business-funded commission and ADR 014 promo eligibility |
| R4 | Beauty appointment availability, lifecycle and notifications. Verify slot races and assigned-only access |
| R5 | Identity OTP guard and Control BFF session boundaries. Exercise expiry, throttling and authorization |
| R6 | Client dispute thread and composer lifecycle |
| R7 | Business onboarding, order actions, employee and service editors |
| R8 | Pro job subflows, completion and evidence, then profile, schedule and dashboard |
| R9 | Control order filters, detail, finance and overview |
| R10 | Group localized messages by feature with key and parameter parity across ru/kk/en. Review checkout, identity, phone sign-in and push packages for shared implementations |
| R11 | Split design capture scenarios around shared fixtures, retain integration cases and audit skips |
| R12 | Independent remeasurement, CI and review reconciliation, build four DEV APKs from one verified main after the PR queue clears |

For R6–R11 capture approved references and real before/after screens per AGENTS.md.
Run formatting, analysis, widget and golden tests, DEV build, emulator smoke and relevant E2E.
Keep navigation, mounted checks, request ordering and dynamic locale changes under test.
