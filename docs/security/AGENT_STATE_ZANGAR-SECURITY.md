# ZANGAR-SECURITY — agent state

- Permanent identifier: **ZANGAR-SECURITY** (assigned by the owner on 2026-12-30; no earlier identifier existed).
- Area: ZANGAR Security & Trust.
- The identifier does not change between stages, sessions, branches or tasks. Temporary subagents use it as a prefix with a unique suffix.
- Every status report starts with the identifier; PR descriptions, task records and messages to other agents carry it.

Verify the state below against `main`, open PRs and CI before relying on it.

## Merged (as of 2026-12-30)

#1035, #1050, #1067, #1075, #1078, #1085, #1095. None of it has been verified on DEV.

## In progress (local, not pushed yet)

| Work | Subagent | Migration | State |
|---|---|---|---|
| Account restrictions and appeals | ZANGAR-SECURITY-RESTRICT | V121 | built; adding erasure of appeal text on account deletion |
| Trust & verification center | ZANGAR-SECURITY-VERIFY | V122 | built; adding erasure of documents on account deletion |
| Data export and policy acceptance | ZANGAR-SECURITY-PRIVACY | V123 | in progress |

## Dependencies

- V121–V123 merge only after #1094 (V106–V119) and #1102 (V120): Flyway order.
- `AccountDeletionService` is also changed by the database stream (ZANGAR-DB): keep additions small.

## Not started

Fraud rules (monitor-only by default), moderation center, versioned security policies, remaining Control sections
of "Security & Trust", KYB provider beyond the manual one, photo sealing in Beauty (owned by the Beauty backend
agent), DEV verification, the final 20-point report.

## Owner decisions pending

Apply the `main` ruleset; Dependabot alerts; retention of security events and documents; operator scoping by city;
before Production: operator MFA, least-privilege admin accounts, off-provider backups.
