# Verified progress

## R5 first slice

ControlAccess shares verified claims checks across the session and proxy routes.
Added rejection cases for expiry, wrong authorized party and decoder failure.
Both local Python identity configuration tests passed. Spring tests pending CI.
Keycloak native grants and OTP flows remain unchanged.

- R0 baseline at 188596a. No open PRs returned at initial search. Architecture Gate
  and Secret Scan passed on main, Home Services jobs were running at inspection.
  File and syntax measurements complete. Dependency cycles, unused code,
  coverage evidence and scenario-level review remain open.
- R2–R12 pending. No runtime, API, schema or visual changes in the inventory.

## R1

R0 merged in #677 (fc6910b). Architecture Gate compares the checked-out tree with
the PR base or push before SHA. Manual runs without a base report counts and
still reject duplicate Flyway versions. Local tests passed (64).
Initial review thresholds flag 80 files. Import graph has 59 cyclic edges
(Business 40, Client 13, Pro 4, Control 2) and zero detected inbound violations
to other apps or services. Count edges, not distinct cycles.

Scope is static direct imports and exports using repository package names and
Java types matching filenames. Same-package references, conditional URI variants,
reflection, generated bindings and runtime injection need separate analysis.
Filename suffixes select the review thresholds, with 500 as fallback.
Keep Dart analyzer checks. Java unused-code and complexity gates remain open.
