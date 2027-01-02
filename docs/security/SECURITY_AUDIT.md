# Security audit, 2026-12-29 (main 67a75cf)

Method: five read-only static reviews (Home Services; Beauty, feature flags and routing; identity and Control BFF; the four
apps; CI/CD and infrastructure) plus local gitleaks, osv-scanner, Trivy, hadolint, checkov, zizmor and semgrep.
No deployed environment was tested. No P0 was found.

This repository is public. Open findings are therefore listed by area and required action only, without reproduction
detail. Do not add exploit steps here.

## Fixed in the first hardening change

| Sev | Area | Fix |
|---|---|---|
| P1 | Apps (identity package) | A late token refresh can no longer restore a signed-out session or overwrite the next account's |
| P1 | Client, Business, Control | Session end closes every screen above the sign-in page (Pro already did) |
| P1 | Home Services catalog | Company content writes need `OFFERS_WRITE`, not mere membership |
| P1 | Home Services account | Session revoke uses the right Keycloak route after an ownership check (stub-tested only) |
| P1 | Home Services rate limit | One caller can no longer consume the shared write budget |
| P2 | Home Services | Verification and restriction of specialists audited; staff see photos only of assigned orders; separate bound for unauthenticated sockets; webhook body capped; manager invitations revocable only with member management |
| P2 | Feature flags, service template | Actuator closed except health; metrics need `metrics-reader`; template docs private and Control audience required |
| P2 | Control Web BFF | Ending the web session ends the identity session; HSTS and referrer policy |
| P2 | CI/CD | Deploy and database jobs accept only images signed from main or a release tag; free-text inputs no longer reach a shell |
| P2 | Dependencies | Guava CVE-2026-102554 patched; new weekly and on-change Java dependency scan |

## Fixed in the second change

- Company members can be removed; a business keeps at least one owner, and invitations left by a removed or demoted member are revoked.

## Open, needs the owner (repository, identity or infrastructure settings)

| Sev | Item | Action |
|---|---|---|
| P1 | `main` has no branch protection | Apply `.github/rulesets/main.json` |
| P1 | Dependabot alerts are off | Enable alerts and security updates (free); consider CodeQL default setup |
| P1 | Identity administration used by automation and services is broader than needed | Replace with least-privilege service accounts before PROD |
| P1 | No backups beyond the provider's short history window | Decide an off-provider encrypted backup (owner decision 2026-12-29 defers it for DEV) |
| P2 | Environment branch restrictions and reviewers not verified | Check every GitHub environment |
| P2 | Operators sign in with a single factor on DEV | Require MFA for PROD operators |

## Open, engineering

| Sev | Item |
|---|---|
| P1 | SMS abuse controls depend on the proxy chain; verify on a deployed environment before real SMS |
| P2 | One-time-code abuse and account-enumeration hardening in the Keycloak extension |
| P2 | Photo metadata is not stripped server-side; a confirmed upload is not made immutable |
| P2 | Account deletion does not cover every personal-data table; retention needs an owner and legal decision |
| P2 | Control operators are not scoped by city |
| P2 | Offline sign-out can leave push registered; no screenshot protection; verified app links are off (PROD blocker) |
| P2 | Database jobs use TLS without certificate verification |
| P2 | Feature-flag writers: handled by PR #1032, not duplicated here |
| P3 | Lists capped at 200 and salon-side audit gaps in Beauty (partly handled by PR #1032); base images not pinned by digest |

## Fixed on 2026-12-30

- Control Web sends a Content-Security-Policy and further browser headers (checked with a local build and Chromium; not on a deployment).
- One-time-code sending: a caller over its own limit no longer uses up a number's quota.

Legal compliance with Kazakhstan personal-data law (localisation, cross-border transfer) is not assessed here.
