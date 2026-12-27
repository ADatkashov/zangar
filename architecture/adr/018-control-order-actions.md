# ADR-018: Control operator actions on orders (cancel, reschedule, communications)

Status: accepted (backend workstream, 2026-12-23)

## Context
Control screens 044 (communications), 045 (reschedule) and 046 (cancel) need server support. Orders already have a state machine in
`BookingService` (compare-and-set transitions, `booking_event` history, a push trigger on `booking_event` insert). Operators must not
bypass it, and every operator action touching money or customers needs a reason and an audit trail.

## Decision
1. **Same machine, new actor.** `ControlOrderActionService` uses the existing guarded repository operations (`transition`,
   `reschedule`, slot availability) and writes the same `booking_event` history with actor role `control`; `BookingService` is untouched
   (its complexity budget is full). No direct status writes. The event trigger enqueues push for the client, the business and the specialist.
2. **Allowed states.** Cancel: pending, confirmed, assigned, accepted, en_route, arrived. in_progress is excluded (disputes handle work
   already started); completed, declined and cancelled answer 409 `invalid_state`. Reschedule: pending, confirmed, assigned, accepted
   (the existing `RESCHEDULABLE`), only to a slot that passes the normal availability check; an accepted job returns to `assigned` so the
   specialist reconfirms.
3. **Mandatory reason.** 5 to 300 characters. Cancel also takes one of the existing cancel categories (stored on the order). The reason is
   kept in the idempotency ledger, in the audit trail and, for cancel, on the event; it is never exposed on client or partner timelines.
4. **Idempotency.** `Idempotency-Key` (8 to 64 URL-safe characters) per operator, ledger table `control_order_action`
   (PK actor + key, request hash). Same key and same payload replays the result (`replayed=true`, no second event or audit row); same key
   with a different payload is 409 `idempotency_conflict`. The order row is locked (`FOR UPDATE`) while claiming the key.
5. **Permissions.** Writes need `DISPUTES_RESOLVE` (support, super_admin) on top of role `control`; reading communications needs
   `ORDERS_READ`. Audit goes to `control_configuration_event` (action + order id; the reason lives in the ledger), because `control_audit_log` only accepts operator and client targets (ADR-016); widening it belongs to the RBAC owner.
6. **Communications are what we store.** The feed merges order events, dispute and support threads, call requests (no numbers or
   recordings), operator actions and internal notes. There is no in-order chat between client and specialist, so none is shown or
   invented. Internal notes (`booking_control_note`) are control-only; an operator who wants to reach the client uses the dispute or
   support thread, not an order note.
7. **Money.** Cancel does not move money: the existing cancel path does not refund either. Refunds stay in the finance flow; the
   integrity check (settings) lists paid-but-cancelled orders without a refund so they are not forgotten.

## Consequences
New migration V68, four endpoints under `/api/v1/control/booking-requests/{id}/`, no change to consumer or partner behaviour.
