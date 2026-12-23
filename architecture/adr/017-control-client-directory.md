# ADR 017: Control client directory, privacy and client block

Status: ACCEPTED 2026-12-22 (decided by the delivery team under the owner's delegation of blocker B12; reversible by a follow-up ADR). Implementation: migration V64, package `clients` in `services/home-services`.

## Context
Slots 010-014 need a client card, order history, addresses, reviews/complaints and block/unblock. The client profile (phone, e-mail) lives in Keycloak (ADR-007); the Control API intentionally exposes no customer identity in orders; saved addresses are consumer-scope (`/me/*`); a Keycloak block would need the admin plane, which ADR-007 forbids for new work.

## Decision
1. **Service-owned data only.** The directory shows: Keycloak `sub` (already the key of the existing client list), display-name snapshot (`user_profile`), order counters by status with first/last order time, review and dispute counters, order history (number, status, service, company, slot, price), reviews (rating, comment, published) and disputes (reason, status, dates). No phone, e-mail, payment methods, device data, order notes or coordinates. Dispute descriptions and messages stay in the dispute screens.
2. **Addresses (slot 012)** are the distinct delivery addresses the client used in orders (street, apartment, entrance, floor, count, last use). Control already sees these per order, so nothing new is disclosed; the saved address book is never exposed. Because it is personal data it needs the separate permission `CLIENTS_ADDRESSES_READ` (super_admin, support). Finance and analyst see counters only.
3. **Access is audited.** Each card/orders/addresses/feedback view writes an append-only `control_audit_log` row (`client.viewed|orders_viewed|addresses_viewed|feedback_viewed`) with actor, role and target subject; no personal data in the row. Operators without an assigned role cannot read any of it.
4. **Block = service-side flag** (`control_client_block`, V64): mandatory reason (<= 500), actor and time; enforced by a request interceptor on `POST /booking-requests` (403 `account_blocked`, reason not revealed to the client). Existing orders continue; sign-in, Keycloak and other consumer features are unaffected, so the decision is reversible and needs no admin plane. Block and unblock are idempotent and audited (`client.blocked|unblocked`, before/after `blocked`, reason). Only known clients can be blocked (404 otherwise), and operator subjects cannot (409), so the endpoint cannot be used to probe or lock arbitrary identities. Permission `CLIENTS_BLOCK` (super_admin, support). A block racing with an order that is already being created takes effect for the next order.
5. **Not done, by design:** a Keycloak account disable (admin plane), showing phone/e-mail (Identity-owned PII; would need an explicit data-access ADR with audit and an Identity read model), notifying the blocked client.

## Consequences
Control gets a useful client card with minimal PII and a complete audit trail. A blocked person can still sign in and use non-ordering features; a full account lock needs a later Identity decision.
