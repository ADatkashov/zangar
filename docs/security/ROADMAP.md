# Security & Trust roadmap

Proposed order (2026-12-30). It is not an approved plan and carries no dates. Priorities and owner decisions need the
owner. Product order remains in the repository `ROADMAP.md`; current work in `NEXT_TASK.md`.

Statuses: NOT_STARTED, IN_PROGRESS, IMPLEMENTED, LOCALLY_VERIFIED, CI_VERIFIED, DEV_VERIFIED, PRODUCTION_READY, BLOCKED.
Current per-component state: `IMPLEMENTATION_STATUS.md`.

## 1. Before any real user data

| Item | Status | Needs |
|---|---|---|
| Protect `main` with the committed ruleset | BLOCKED | repository setting, owner (`SECURITY_AUDIT.md`) |
| Dependency alerts | BLOCKED | repository setting, owner |
| Least-privilege identity administration accounts | NOT_STARTED | engineering and owner |
| Off-provider encrypted backups and restore test | BLOCKED | owner decision (deferred for DEV) |
| Verify SMS abuse controls on a deployed environment | NOT_STARTED | DEV deployment |
| Remaining open engineering findings, P1 first | NOT_STARTED | `SECURITY_AUDIT.md` |

## 2. Make the existing platform observable

| Item | Status |
|---|---|
| Deploy the trust module and Control screens to DEV and check them against the real backend | NOT_STARTED |
| Retention for security events and fraud records | NOT_STARTED |
| Alerts for security signals (incidents, fraud cases, refusals) | NOT_STARTED |
| Verify that monitoring and alert delivery run on a deployed environment | NOT_STARTED |
| Security events from Beauty and Identity | NOT_STARTED |

## 3. Trust, moderation, privacy

| Item | Status | Details |
|---|---|---|
| Unified verification state for companies and specialists | NOT_STARTED | `TRUST_PLATFORM.md` |
| Content reporting by users and a single moderation queue | NOT_STARTED | `MODERATION.md` |
| Appeals | NOT_STARTED | `MODERATION.md` |
| Account deletion covering all services and tables | IN_PROGRESS | `DATA_PRIVACY.md`; owned by the Platform/Identity stream |
| Operator list of account deletion requests; role overview | LOCALLY_VERIFIED | read only; not deployed |
| Own data export and terms/privacy acceptance records (Home Services) | LOCALLY_VERIFIED | API only; not deployed; Beauty and Identity data not included |
| Privacy request register beyond deletions | NOT_STARTED | |
| Versioned security policies with approval and rollback | LOCALLY_VERIFIED | `SECURITY_POLICIES.md` |

## 4. Fraud

| Item | Status |
|---|---|
| Tune monitor-only rules on real data | BLOCKED (no real traffic) |
| More signals (accounts, SMS, reviews, referrals, payments) | NOT_STARTED |
| Refusal of one action (booking limit, `ENFORCE`) | LOCALLY_VERIFIED; off by default, turning it on needs an owner decision |

## 5. Before a production launch

Operator MFA, two-person approval for dangerous actions, city scoping of operators, shared or edge rate limiting, SAST
and mobile testing in CI, external penetration test, incident runbook exercise, legal review. All NOT_STARTED except
where `PRODUCTION_READINESS.md` says otherwise.

## Anti-fraud: booking limit and erasure (V124, 2026-12-31)

Local commit only, not pushed or deployed. Adds `ENFORCE` for `client_booking_burst` alone (refuses a new order; off by
default), signal facts, the monitor-only `client_dispute_burst` rule, and erasure of signals and cases with the account.
Deploy API and Control together. Flyway `V124` must merge after V121-V123. Next: a Client app text for
`booking_limit_reached`, DEV verification, thresholds from monitor data.
