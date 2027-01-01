# ZANGAR-SECURITY — agent state

- Permanent identifier: **ZANGAR-SECURITY** (assigned by the owner on 2026-12-30; no earlier identifier existed).
- Area: ZANGAR Security & Trust.
- The identifier does not change between stages, sessions, branches or tasks. Temporary subagents use it as a prefix with a unique suffix.
- Every status report starts with the identifier; PR descriptions, task records and messages to other agents carry it.

Verify the state below against `main`, open PRs and CI before relying on it.

## Merged (as of 2026-12-31)

#1035, #1050, #1067, #1075, #1078, #1085, #1095, #1103 (V121-V124), #1182 (versioned security policies, V131), #1199
(metrics client, DEV security checks), #1222 (script fix). The `zangar-metrics` realm change is applied on DEV.

## DEV verification

`services/home-services/ops/dev_security.py` (workflow "Home Services DEV Smoke", input `security_checks`), run
53047813727: 76 of 76 passed. What it covers and what it does not is in `IMPLEMENTATION_STATUS.md`.

## Coordination

ZANGAR-ORCHESTRATOR sets priority and merge order. The moderation center belongs to ZANGAR-CONTROL; restriction and
anti-fraud rules and their API stay with ZANGAR-SECURITY, and contract changes are agreed before editing its screens.
#1148 (V130) is in `main`; V131 is checked on the merged tree.

## Next

DEV verification of verification with documents, anti-fraud rules and incidents; restriction and anti-fraud API
contract with ZANGAR-CONTROL; SMS abuse limits behind the real proxy chain; OTP brute-force and enumeration hardening;
account restrictions for Beauty. The feature-flag list restriction is ZANGAR-CONTROL's.

## Not started

Remaining Control sections of "Security & Trust", passkeys and step-up, KYC/KYB provider beyond the manual one.

## Owner decisions pending

How manual account deletion is completed (verification documents of linked specialists, company members and
operators are not erased); free text already in the append-only Control audit log;
Apply the `main` ruleset; Dependabot alerts; retention of security events and documents; operator scoping by city;
before Production: operator MFA, least-privilege admin accounts, off-provider backups.
