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

## Complexity rollout

The impact job uses the R0 Tree-sitter versions for consistent Java and Dart
parsing. These are CI-only tools. Run `python -m scripts.complexity_quality
--base origin/main` at the repository root. A blank base reports all findings.
For each metric the initial review threshold is the sorted R0 value at index
floor(0.95 × N), with zero-based indexing, excluding paths containing /test/.

| Language | Files | CC proxy | Weighted decisions | Longest method | Depth | Max types |
|---|---:|---:|---:|---:|---:|---:|
| Java | 183 | 76 | 70 | 51 | 3 | 32 |
| Dart | 291 | 112 | 105 | 221 | 3 | 30 |

Counts are per file. Review new paths, renames and first crossings in CI logs.
When a metric already exceeds its threshold on the base, further growth fails
the check. Unsupported syntax is reported and excluded from this comparison.
The size and cycle checks remain separate. Conditional Dart import/export
alternatives and part URIs are included in the static graph. Java dependencies
without explicit imports still require review.
