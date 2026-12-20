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

## R4 first slice

Extracted AppointmentReviewService and SpecialistTimeOffService from AppointmentService
(647 → 478 lines). Unified the duplicate partner-scoped specialist check.
Method and literal comparison identified only that expected deduplication and
new helper methods and bean annotations. Beauty integration CI pending.

## R1

R0 merged in #677 (fc6910b). Architecture Gate compares the checked-out tree with
the PR base or push before SHA. Manual runs without a base report counts and
still reject duplicate Flyway versions. Local tests passed (64).
Initial review thresholds flag 80 files. Import graph has 59 cyclic edges
(Business 40, Client 13, Pro 4, Control 2) and zero detected inbound violations
to other apps or services. Count edges, not distinct cycles.

## R6 first slice

HttpBackend 963 → 915 lines. BookingTransport owns error decoding and timeout.
HttpThreadsApi handles ticket and thread requests. HttpBackend preserves the
public surface. Local Flutter 3.50.1 analysis passed with fatal infos and all
295 enabled tests passed including checkout goldens. 24 skipped.

### R1 limitations

Scope is static direct imports and exports using repository package names and
Java types matching filenames. Same-package references, conditional URI variants,
reflection, generated bindings and runtime injection need separate analysis.
Filename suffixes select the review thresholds, with 500 as fallback.
Keep Dart analyzer checks. Java unused-code and complexity gates remain open.

## R2 first slice

R1 merged in #678 (1cbd782). Extracted dispute SQL (237 lines), use cases
(299) and shared BookingAccess (61). BookingRepository 1594 → 1377 lines,
BookingService 1299 → 994. Existing partner, specialist, Control, consumer and
photo tests retained. Gradle distribution download refused locally. JVM checks
require Actions. Booking lifecycle and other SQL boundaries remain pending.

## R3 first slice

Prepared independently against 4752c56. PaymentsService 729 → 466 lines.
SettlementLedger handles captures, reversals and provider receipts. SettlementQueries
owns finance projections and FINANCE_READ. IntentRow shares the exact projection
and mapper between locked commands and reads. Commission tests use the moved
calculation unchanged. Local syntax and literal comparison passed. PR #681 passed CI and merged as 64be1eb.
Marketing push arrived separately in #672. Reassess before changing marketing.
