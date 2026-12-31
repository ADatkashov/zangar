# ZANGAR-SECURITY — agent state

- Permanent identifier: **ZANGAR-SECURITY** (assigned by the owner on 2026-12-30; no earlier identifier existed).
- Area: ZANGAR Security & Trust.
- The identifier does not change between stages, sessions, branches or tasks. Temporary subagents use it as a prefix with a unique suffix.
- Every status report starts with the identifier; PR descriptions, task records and messages to other agents carry it.

Verify the state below against `main`, open PRs and CI before relying on it.

## Merged (as of 2026-12-30)

#1035, #1050, #1067, #1075, #1078, #1085, #1095. None of it has been verified on DEV.

## In review (PR #1103, draft)

Account restrictions and appeals (V121), trust and verification center (V122), data export and policy acceptance
(V123). Built by ZANGAR-SECURITY-RESTRICT, -VERIFY, -PRIVACY, combined by -INTEGRATE; each block had an
independent review (ZANGAR-SECURITY-REVIEW). Local checks on the combined tree: gradle 761 tests, 0 failed, 1
skipped; unittest 465 OK; four quality gates exit 0; Control analyze and tests passed and
`ops/ci-db-privileges.sh` passed before the last export-only commit. Not verified on DEV.

## Dependencies

- V121–V123 merge only after #1094 (V106–V119) and #1102 (V120): Flyway order.
- `AccountDeletionService` is also changed by the database stream (ZANGAR-DB): keep additions small.

## Not started

Fraud rules (monitor-only by default), moderation center, versioned security policies, remaining Control sections
of "Security & Trust", KYB provider beyond the manual one, photo sealing in Beauty (owned by the Beauty backend
agent), DEV verification, the final 20-point report.

## Owner decisions pending

How manual account deletion is completed (verification documents of linked specialists, company members and
operators are not erased); free text already in the append-only Control audit log;
Apply the `main` ruleset; Dependabot alerts; retention of security events and documents; operator scoping by city;
before Production: operator MFA, least-privilege admin accounts, off-provider backups.
