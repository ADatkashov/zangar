# Authorization matrix

From the code on this branch (2026-12-29). **[I]** implemented, **[N]** not implemented, **[U]** unverified.
The code is authoritative; update this file when a role or permission changes.

## Layers **[I]**

1. Deny by default: every request needs a valid JWT except the public routes below.
2. `/api/v1/control/**` also needs audience `zangar-control-api`.
3. Each handler declares a platform role (`@PreAuthorize`).
4. Ownership or tenant is resolved from the token subject, not from request input.
5. Operators additionally need a permission from the service's own operator table (fails closed).

## Public routes **[I]**

| Service | Without a token |
|---|---|
| All | health probes; OpenAPI document when `api-docs-public` is true (the `prod` profile guard of Home Services refuses true) |
| Home Services | guest catalogue, home and geo `GET`s; payment webhooks (HMAC); `/ws` handshake (token checked on STOMP CONNECT) |
| Beauty | `GET /api/v1/public/**` |

Actuator metrics need the `metrics-reader` role; other actuator paths are denied.

## Platform roles (Identity)

| Role | App | Notes |
|---|---|---|
| `consumer` | Client | default |
| `business` | Business | Home Services also grants it for an active company entitlement, only to the Business client |
| `pro` | Pro | Beauty can assign this role only (its service account) |
| `control` | Control | operator; needs a permission below as well |

## Company roles, Home Services (ADR-015) **[I]**

| Permission | OWNER | MANAGER | STAFF | VIEWER |
|---|---|---|---|---|
| Offers read / write | yes / yes | yes / yes | yes / no | yes / no |
| Schedule read / write | yes / yes | yes / yes | yes / own | yes / no |
| Bookings read | all | all | assigned | all |
| Bookings write | yes | yes | assigned | no |
| Complete booking | yes | yes | no | no |
| Disputes read / write | yes / yes | yes / yes | yes / no | yes / no |
| Finance read / write | yes / yes | yes / no | no | no |
| Confirm payment | yes | yes | no | no |
| Members manage / invite lower roles | yes / yes | no / yes | no | no |
| Profile read / write | yes / yes | yes / no | no | no |

Member removal (`MEMBERS_MANAGE`) refuses self-removal and removal of the last owner.

## Operator permissions, Home Services (ADR-016) **[I]**

| Permission | super_admin | support | finance | catalog | analyst |
|---|---|---|---|---|---|
| ADMINS_MANAGE, AUDIT_READ, PARTNERS_MANAGE | yes | | | | |
| SECURITY_READ, SECURITY_MANAGE | yes | | | | |
| CLIENTS_READ | yes | yes | yes | | yes |
| CLIENTS_ADDRESSES_READ, CLIENTS_BLOCK | yes | yes | | | |
| ORDERS_READ | yes | yes | yes | yes | yes |
| DISPUTES_RESOLVE, CHAT_REVIEW | yes | yes (both) | | | |
| FINANCE_READ, FINANCE_WRITE | yes | | yes | | |
| CATALOG_WRITE | yes | | | yes | |
| ANALYTICS_READ | yes | | | | yes |

Three marketing roles exist besides these (`OperatorRole.java`): marketing_admin (MARKETING_READ, WRITE, APPROVE,
BUDGET, PARTNER_LEADS), marketing_manager (MARKETING_READ, WRITE, PARTNER_LEADS) and marketing_analyst
(MARKETING_READ). Of the other roles, support has MARKETING_READ; finance also MARKETING_BUDGET; catalog also
MARKETING_WRITE and APPROVE; analyst MARKETING_READ. MARKETING_SPEND_CONFIRM is super_admin only. Control shows the
enforced list under Security & Trust, «Roles and permissions».

Restriction list and appeal decisions follow the kind: client needs `CLIENTS_BLOCK`, specialist `CATALOG_WRITE`; the
restricted person reads and appeals only their own (`consumer` or `pro`).

Specialist verification and restriction use `CATALOG_WRITE`; deciding a connection request (`PARTNERS_MANAGE`) sets
them too. Bootstrap super admins come from deployment configuration.
Deactivation applies on the next request.

## Other services

| Service | Rule |
|---|---|
| Beauty | Own operator table: super_admin (all), support and finance (orders read), catalog (catalog write, orders read), analyst (analytics, orders read). Company and specialist context from the subject; deactivated or restricted specialists are refused **[I]**. Company sub-roles **[N]** |
| Feature Flags | Evaluate: any authenticated caller. Control list and change: role `control` and Control audience. Operator permission on changes **[N]** (tracked in the audit) |
| Control Web BFF | Verified `control` token, both audiences, its own client; CSRF protection; forwards only Control, own-security and city paths **[I]** |
| Geography | Health endpoint only |

## Enforcement evidence

Guard and matrix tests are listed in `SECURITY_TEST_MATRIX.md`. City-scoped operators **[N]**.
