# ADR 015: Roles inside a business (Business RBAC)

Status: ACCEPTED by the owner on 2026-12-20 (matrix and one-partner-per-subject as proposed). Implementation in steps; step 1 = migration V50, `PartnerAccess`, finance gating. Reversible until members/invitations ship.

## Context
Platform roles (`consumer`, `business`, `pro`, `control`) are enforced with `@PreAuthorize`, and the tenant is derived from the token
subject (`partner_member` -> `partner`). Review of 2026-12-20 found no role inside a business: `partner_member.subject` is the primary
key (one person, one partner) and there is no role column, so every member has full access to the partner's offers, schedule,
specialists, bookings, disputes and finances. A real business needs an owner, managers and staff with different rights, and Control
needs to see who did what.

## Decision (proposed)
1. **Roles per membership:** `OWNER`, `MANAGER`, `STAFF`, `VIEWER`. One OWNER at least per partner; the last OWNER cannot be removed or
   demoted. Roles are data in `partner_member.role`, never a token claim chosen by the client. The Keycloak role stays `business`.
2. **Permission matrix** (server-side, one place, default deny):

   | Area | OWNER | MANAGER | STAFF | VIEWER |
   |---|---|---|---|---|
   | Offers and prices | write | write | read | read |
   | Schedule, specialists | write | write | own schedule | read |
   | Booking requests (accept/decline/complete) | write | write | assigned only | read |
   | Disputes and support | write | write | read | read |
   | Finance (payouts, commission, requisites) | write | read | none | none |
   | Members and invitations | write | invite STAFF/VIEWER | none | none |
   | Partner profile and legal data | write | read | none | none |

   The matrix is a starting point for the owner to change, not a final product decision.
3. **Membership model:** drop the one-partner-per-subject key only if the owner wants a person in several businesses; the proposal
   keeps one partner per subject for now (smaller blast radius) and makes `(subject)` unique with a `role` column.
4. **Invitations:** an OWNER/MANAGER creates a time-limited, single-use invitation bound to a phone number; acceptance requires the
   normal phone sign-in (6-digit Keycloak OTP). No password, no shared login, no role in the invitation link that the invitee can edit.
5. **Enforcement:** a `PartnerAccess` service resolves `(subject) -> (partner, role)` once per request and exposes
   `require(Permission)`; controllers call it next to `@PreAuthorize('ROLE_business')`. Cross-tenant access keeps returning 404-like
   responses; insufficient role returns 403 `insufficient_role`.
6. **Audit:** every membership change and every finance/permission-sensitive write records actor, role, action and time in an
   append-only table visible to Control. No personal data beyond what is already stored.
7. **Migration:** existing members become `OWNER` (they have full access today), so behaviour does not regress. Rollback: ignore the
   column; the old check is `partner_member` existence.
8. **Apps:** the Business app hides what the role cannot do, but the server is the authority; the contract adds `role` and
   `permissions` to the session payload. No invented data: screens without a backend field show an honest absence.

## Consequences
+ Least privilege inside a business; auditable changes. - New table/columns, invitation flow, contract change, tests for every cell
of the matrix and for last-owner protection. - Does not change Identity realms or platform roles.

## Not decided here
Multi-business membership, staff payroll or commission visibility, per-specialist data scoping beyond "assigned only", and any
change to Beauty (separate domain; it would adopt the same pattern in its own database, no shared tables).

## Next steps after approval
Migration and `PartnerAccess` with tests (matrix table-driven, last-owner, cross-tenant), invitation endpoints, Control read-only view,
Business app screens against the owner references in `design/home-services/business/`.
