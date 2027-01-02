# ZANGAR-SECURITY — agent state

- Permanent identifier: **ZANGAR-SECURITY** (assigned by the owner on 2026-12-30; no earlier identifier existed).
- Area: ZANGAR Security & Trust.
- The identifier does not change between stages, sessions, branches or tasks. Temporary subagents use it as a prefix with a unique suffix.
- Every status report starts with the identifier; PR descriptions, task records and messages to other agents carry it.

Verify the state below against `main`, open PRs and CI before relying on it.

## Merged (as of 2027-01-01)

#1035, #1050, #1067, #1075, #1078, #1085, #1095, #1103 (V121-V124), #1182 (versioned security policies, V131), #1199
(metrics client, DEV security checks), #1222 (script fix), #1233, #1254 (edge address), #1273 (DEV checks), #1285 (migrator TLS). The `zangar-metrics` realm change is applied on DEV.

## DEV verification

`services/home-services/ops/dev_security.py` (workflow "Home Services DEV Smoke", input `security_checks`), run
53075417835 (main `f931495f`): 95 of 95 passed, incidents and risk rules included. The per-IP SMS limit (#1233) was
checked separately on 2027-01-01. What it covers and what it does not is in `IMPLEMENTATION_STATUS.md`.

## DEV test sends

DEV identity has one SMS budget per clock hour for everyone (150 for +77 numbers, 200 in total). Rate-limit probes
spend it: on 2027-01-01 mine broke DEV sign-in for all agents until 02:00 UTC. Keep probes well below it.

## Coordination

ZANGAR-ORCHESTRATOR sets priority and merge order. The moderation center belongs to ZANGAR-CONTROL; restriction and
anti-fraud rules and their API stay with ZANGAR-SECURITY, and contract changes are agreed before editing its screens.
#1148 (V130) is in `main`; V131 is checked on the merged tree.

## Next

The client address in Keycloak events outside the phone steps; OTP brute-force and enumeration hardening; account
restrictions for Beauty; second-operator approval and rollback; push after an offline sign-out; certificate
verification for the services' runtime database connections. The feature-flag list restriction is ZANGAR-CONTROL's.

Checked and closed on 2027-01-01: verification with documents and one fraud rule on DEV (run 53089584711);
confirmed photo uploads are served from a sealed copy and Beauty strips photo metadata (already in both services);
ZANGAR-CONTROL knows of no missing fields or endpoints for restrictions, anti-fraud or verification (its
Security & Trust screens are not yet ported to V3.1).

## Not started

Remaining Control sections of "Security & Trust", passkeys and step-up, KYC/KYB provider beyond the manual one.

## Owner decisions pending

How manual account deletion is completed (verification documents of linked specialists, company members and
operators are not erased); free text already in the append-only Control audit log;
Apply the `main` ruleset; Dependabot alerts; retention of security events and documents; operator scoping by city;
before Production: operator MFA, least-privilege admin accounts, off-provider backups.
