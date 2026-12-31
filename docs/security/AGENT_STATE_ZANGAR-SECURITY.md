# ZANGAR-SECURITY — agent state

- Permanent identifier: **ZANGAR-SECURITY** (assigned by the owner on 2026-12-30; no earlier identifier existed).
- Area: ZANGAR Security & Trust.
- The identifier does not change between stages, sessions, branches or tasks. Temporary subagents use it as a prefix with a unique suffix.
- Every status report starts with the identifier; PR descriptions, task records and messages to other agents carry it.

Verify the state below against `main`, open PRs and CI before relying on it.

## Merged (as of 2026-12-31)

#1035, #1050, #1067, #1075, #1078, #1085, #1095, #1103 (restrictions, verification center, data export, anti-fraud,
V121-V124; `main-gate` green on `39ab2384`). None of the features is verified on DEV.

## In review

Versioned security policies with second-operator approval and rollback (V131): Home Services API and the Control
"Policies" tab. Records only.

## Coordination

ZANGAR-ORCHESTRATOR sets priority and merge order. The moderation center belongs to ZANGAR-CONTROL; restriction and
anti-fraud rules and their API stay with ZANGAR-SECURITY, and contract changes are agreed before editing its screens.
#1148 (V130) is in `main`; V131 is checked on the merged tree.

## Not started

Remaining Control sections of "Security & Trust", passkeys and step-up, KYC/KYB provider beyond the manual one, DEV
verification.

## Owner decisions pending

How manual account deletion is completed (verification documents of linked specialists, company members and
operators are not erased); free text already in the append-only Control audit log;
Apply the `main` ruleset; Dependabot alerts; retention of security events and documents; operator scoping by city;
before Production: operator MFA, least-privilege admin accounts, off-provider backups.
