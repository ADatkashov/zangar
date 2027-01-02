# Security policies

Rules in force in this repository (2026-12-30) and where each is enforced. Policy texts are kept in Control (below);
they are records and enforce nothing. Fraud risk rules are versioned separately (`FRAUD_ENGINE.md`). Values below come from
code and configuration defaults; deployed values are unverified. Not a legal or compliance statement.

## Versioned policy texts (V131)

Control, Security & Trust, Policies (`/api/v1/control/security/policies`). Nine keys: access, account recovery,
acceptable content, verification, data retention, incident response, operator conduct, vendor review, backups.

- Reading needs `SECURITY_READ`; writing and deciding `SECURITY_MANAGE` (only `super_admin` holds it).
- A version takes effect when an operator other than its author approves it (service and database both refuse
  self-approval). The author may withdraw their own draft. One pending version per policy.
- Going back to an earlier approved text is a new version that needs approval.
- Versions and decisions are append-only; each change is audited and recorded as a security event.
- Two distinct active operators are needed to put anything in force.
- No text is shipped with the code: every policy starts empty.

## Access

| Policy | Enforcement |
|---|---|
| Every request is denied unless authenticated, except listed public routes | service security configuration |
| Each handler declares a role; operators also need a permission | guard tests (`AUTHORIZATION_MATRIX.md`) |
| Tenant and ownership come from the token subject | service code and matrix tests |
| Runtime database role cannot migrate | separate roles; isolation tests |
| Operator MFA for production | NOT_STARTED as a verified setting (`IDENTITY.md`) |
| Two-person approval for dangerous operator actions | only for policy versions; otherwise NOT_STARTED |
| Periodic access review | NOT_STARTED |

## Sign-in and sessions

Code length, lifetime, attempts, SMS limits, token and session lifetimes: `IDENTITY.md`.

## Request limits (in memory, per instance)

| Service | Limit | Default per minute |
|---|---|---|
| Home Services | authenticated writes per token / all callers | 300 / 5000 |
| Home Services | anonymous public reads per address | 180 |
| Beauty | anonymous public reads per address | 120 |
| Beauty | booking writes per account | 20 |
| Feature Flags, Geography | none in the service | NOT_STARTED |

Edge rate limiting and a web application firewall: NOT_STARTED.

## Data and secrets

- No secrets, production credentials or personal data in Git, logs, tickets or CI artifacts (`AGENTS.md`).
- Secrets live in the hosting secret store or GitHub secrets; scanned by `secret-scan.yml`.
- Security events and incidents carry ids and codes only.
- Retention and deletion: `DATA_PRIVACY.md`.
- Scheduled secret rotation: NOT_STARTED. Rotation steps: `INCIDENT_RESPONSE.md`.

## Change and delivery

| Policy | Enforcement |
|---|---|
| Merge only with green required CI and no unresolved findings | `AGENTS.md`; ruleset `.github/rulesets/main.json`, applied 2027-01-02 (`docs/ci-cd/BRANCH_PROTECTION.md`) |
| Fixable HIGH dependency findings block; exceptions expire (at most 90 days) with a named owner | `dependency-scan.yml`, `.trivyignore.yaml` |
| Deploy and database jobs use signed images | deploy workflows |
| Terraform for Render and Neon; no unapproved paid resources; scoped, approved applies | infrastructure standard, `AGENTS.md` |
| `prod` profile refuses unsafe settings | `ProductionConfigGuard` in Home Services and Beauty |
| Destructive production operations need separate authorization | `AGENTS.md` |

## Disclosure and incidents

- Unfixed weaknesses are recorded in this public repository only in general terms.
- Incident lifecycle and severity guide: `INCIDENT_RESPONSE.md` (severity needs owner approval).
- A public vulnerability reporting policy (`SECURITY.md`): NOT_STARTED.

## Missing written policies

Nothing is written or approved yet. Acceptable content, verification criteria, data retention periods, privacy notice and terms, operator conduct and
offboarding, vendor and data processing review, backup policy. Texts NOT_STARTED; several need an owner or legal decision.
