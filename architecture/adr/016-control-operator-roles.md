# ADR 016: Control operator roles, administrators and audit log

Status: ACCEPTED 2026-12-22 (decided by the delivery team under the owner's delegation of blockers B3, B11, B12 on 2026-12-22; reversible by a follow-up ADR). Implementation: migration V63, package `operators` in `services/home-services`. Implementation status is tracked in NEXT_TASK.md, never here.

## Context
ADR-007 keeps platform roles in Keycloak (`consumer`, `business`, `pro`, `control`) and puts business roles, permissions and business audit in the owning service; it forbids new calls to the Keycloak admin plane for granting roles. Control has one realm role, so every operator can do everything (blockers B3/B11). Control also needs a list of administrators, role changes, deactivation and an audit trail (slots 102-108) without a second auth system and without new admin-plane writes.

## Decision
1. **Two layers.** Layer 1 stays the gate: realm role `control` + audience `zangar-control-api` (filter chain + `@PreAuthorize("hasAuthority('ROLE_control')")`). Layer 2 is new and only narrows: a service-owned table `control_operator` keyed by the Keycloak `sub` (issuer+sub link, no phone/e-mail as identifier) holds exactly one role per operator: `super_admin`, `support`, `finance`, `catalog`, `analyst`. No claim in the token carries it; the client cannot choose it.
2. **Permissions, not role names, are checked.** `OperatorRole` maps a role to `OperatorPermission`s in one place (default deny). Endpoints use `@PreAuthorize("@operators.can(authentication, 'CLIENTS_BLOCK')")`. Matrix:

   | Permission | super_admin | support | finance | catalog | analyst |
   |---|---|---|---|---|---|
   | ADMINS_MANAGE, AUDIT_READ | yes | - | - | - | - |
   | CLIENTS_READ | yes | yes | yes | - | yes |
   | CLIENTS_ADDRESSES_READ (personal data) | yes | yes | - | - | - |
   | CLIENTS_BLOCK | yes | yes | - | - | - |
   | ORDERS_READ | yes | yes | yes | yes | yes |
   | DISPUTES_RESOLVE | yes | yes | - | - | - |
   | FINANCE_READ | yes | - | yes | - | - |
   | FINANCE_WRITE (refunds) | yes | - | yes | - | - |
   | CATALOG_WRITE | yes | - | - | yes | - |
   | ANALYTICS_READ | yes | - | - | - | yes |
   | PARTNERS_MANAGE (business applications, partner and specialist onboarding) | yes | - | - | - | - |

   Every `/api/v1/control/**` operation carries one of these checks, except `GET /control/me`; reads shared by all operators use `ORDERS_READ`. The per-operation list is pinned by `ControlPermissionMatrixTest`.
3. **Assignment only by super_admin, inside the service.** Invite-by-subject, role change, deactivate and activate are service writes (`/api/v1/control/admins*`), never Keycloak admin calls. Granting the realm role `control` to a person remains an Identity/infrastructure action; the service table cannot grant access by itself, it only narrows it. An operator with the realm role but no active row has no fine-grained permission (deny by default on new endpoints) and sees an honest empty state.
4. **Immediate effect.** The role is read from the database on every request (indexed primary key, no cache). Deactivation and role change apply on the next request, which is stricter than Keycloak's 5-minute access-token lifetime (ADR-007). Endpoints that existed before this ADR were moved to `@operators.can(...)` on 2026-12-29, so deactivation closes every Home Services Control operation and its realtime signals; other services have their own checks.
5. **Safeguards.** Self role change/deactivation is refused; an active super_admin cannot be demoted or deactivated when no other active super_admin or bootstrap subject would remain (row-locked check inside the transaction; in practice only a concurrent mutual demotion can reach it, because the caller is itself an active super_admin and may not change itself); every mutation is idempotent where natural (deactivating an inactive operator is a no-op without an audit row). **Bootstrap:** the first super_admin cannot be created through the API, so deployment configuration `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` (comma-separated subjects, empty by default, no data in Git) always resolves to super_admin. It is also the recovery path if every row is deactivated. Bootstrap subjects cannot be invited, demoted or deactivated through the API.
6. **Audit log** `control_audit_log` (V63): append-only (trigger rejects UPDATE/DELETE/TRUNCATE; the runtime role has only SELECT/INSERT). Columns: actor subject and role, `action` (`operator.invited|role_changed|deactivated|activated`, `client.viewed|orders_viewed|addresses_viewed|feedback_viewed|blocked|unblocked`), target type/id, `before_state`/`after_state` jsonb limited to changed non-personal fields (role, active, blocked), optional reason (<= 500 chars), timestamp. **No IP address, no JWT, no request body, no phone/address.** Written in the caller's transaction, so an action and its audit row commit or fail together. Read: `GET /api/v1/control/audit-log` (AUDIT_READ, super_admin) with filters actor, action, target type/id, from/to and pagination (limit <= 100, newest first). The older `control_configuration_event` table (catalog/banner changes) is left untouched; unifying it is a later step.
7. **Sessions and security events (slots 106, 108): honest absence.** Operator sessions and sign-in/security events live in Keycloak. Reading them needs the admin plane, which ADR-007 forbids for new work, and the service has no data of its own. The API therefore exposes none, the screens must show "not available from this service" and never invented data. Activity of an administrator inside Control is available through the audit-log actor filter. Revisit only with a read-only admin-plane decision recorded in its own ADR.

## Amendment 2026-12-29: marketing roles (V92)
The marketing platform (ADR-014) has its own permissions instead of borrowing CATALOG_WRITE and ORDERS_READ:

| Permission | super_admin | catalog | finance | support, analyst | marketing_admin | marketing_manager | marketing_analyst |
|---|---|---|---|---|---|---|---|
| MARKETING_READ | yes | yes | yes | yes | yes | yes | yes |
| MARKETING_WRITE | yes | yes | - | - | yes | yes | - |
| MARKETING_APPROVE | yes | yes | - | - | yes | - | - |
| MARKETING_BUDGET (limits) | yes | - | yes | - | yes | - | - |
| MARKETING_SPEND_CONFIRM (owner confirmation of spend) | yes | - | - | - | - | - | - |
| PARTNER_LEADS | yes | - | - | - | yes | yes | - |

Existing roles keep the marketing access they had. The three new roles see no orders, clients or finance. Home banners belong to the Marketing section, so they use MARKETING_READ and MARKETING_WRITE (every role that could read or write them still can).

## Rollout
PR 1 (this ADR, V63, core guard, `GET /control/me`), PR 2 (admins + audit endpoints), PR 3 (clients, ADR-017, V64). Existing Home Services Control endpoints were moved to `@operators.can(...)` on 2026-12-29 with allowed/denied tests. Follow-up: extend the Flutter shell to hide sections and actions from `GET /control/me`.

## Consequences
Positive: fine-grained RBAC and a tamper-resistant audit trail with no Keycloak write path, no second auth system, no secrets. Negative: the realm role must still be removed in Keycloak for a leaver, because other services do not read this table. Super_admin rows are data: a database compromise can add one (mitigated by append-only audit and bootstrap configuration being separate from data).
