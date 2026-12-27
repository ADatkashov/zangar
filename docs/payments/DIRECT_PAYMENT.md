# Direct Payment Mode (ADR 019)

ZANGAR does not take, hold or move money. The client pays the business partner directly (Kaspi QR, remote
payment, cash, card on the partner's POS terminal or another official instrument of the partner) after
confirming that the work is done. Commission is 0%. The business never owes ZANGAR anything for an order.
The fiscal receipt is issued by the business partner under the applicable rules.

A recorded confirmation is a statement by a person, **never** a bank verification. Every UI must say
"confirmed by the business", not "verified".

## Modes
`zangar.payments.mode` = `direct` (default) | `online`. `online` needs a real provider and the owner's
approval (`zangar.payments.online-approved=true`); the mock provider works only outside `prod`.
The mode is stored on each payment: switching modes never changes history, never asks to pay a paid order
again, and unfinished direct payments are still finished directly.

## Lifecycle (direct)
`created` (method chosen) -> client "I paid" -> `processing` (awaiting confirmation) -> business confirms ->
`succeeded`. Business rejects -> back to `created` with `rejectionReason`. The business may confirm from
`created` too (cash handed over), and after a cancelled or failed payment at the current order amount. Client may
cancel only a `created` payment. Only a business confirmation
makes an order paid. Amount is always computed by the server.

Who may confirm: business OWNER or MANAGER; a specialist only if the OWNER granted it in payment settings.
Nobody may confirm payment of their own order.

## Manual returns
Money goes back outside ZANGAR. States: `requested` (Control or a dispute decision asks the business) ->
`sent` (business states it returned the money) -> `confirmed` (client confirms receipt; a Control operator
may close with a mandatory reason). `rejected` = client says it did not arrive; the business may send again.
`cancelled` = a request withdrawn by Control. `refundedTenge` grows only on `confirmed`.

## API (all under /api/v1, amounts integer tenge)
`Method` = `kaspi_qr | remote | cash | card_pos | other`.

`Payment` = `{id, orderId, orderNumber, status, amountTenge, commissionTenge, refundedTenge, provider,
currency, createdAt, mode, method, instructions, claimedAt, confirmedAt, confirmedByRole
(business|specialist), rejectedAt, rejectionReason, partnerName, openReturns}`; status =
`created|processing|succeeded|failed|cancelled|refunded|partially_refunded`.

`Return` = `{id, intentId, orderId, orderNumber, amountTenge, reason, state, method, requestedByRole
(business|control), createdAt, sentAt, closedAt, closedByRole, closeNote, disputeId}`.

`HistoryEntry` = `{type, at, actorRole, amountTenge, reason}`; type e.g. `payment.created`,
`payment.method_changed`, `payment.claimed`, `payment.confirmed`, `payment.rejected`, `payment.cancelled`,
`payment.return_requested|return_sent|return_confirmed|return_rejected|return_cancelled`.

### Client (role consumer)
- `GET /me/payment-config` -> `{mode, savedMethodsSupported}`. Saved cards/wallet UI only when true.
- `GET /me/orders/{id}/payment-options` -> `{mode, orderId, amountTenge|null, currency, payable,
  blockedReason (completion_not_confirmed|no_amount|already_paid|null), partnerName,
  methods:[{kind, instructions|null}]}`
- `POST /me/orders/{id}/payment-intents` body `{"method": Method}`, header `Idempotency-Key` -> `Payment`
  (201 new, 200 existing; on a `created` payment a different method changes it)
- `GET /me/orders/{id}/payment` -> `Payment` (404 `payment_not_found`)
- `POST /me/payments/{intentId}/claim` -> `Payment` (idempotent)
- `POST /me/payments/{intentId}/cancel` -> `Payment`
- `GET /me/payments` -> `[Payment]`
- `GET /me/payments/{intentId}` -> `{payment, history:[HistoryEntry], returns:[Return]}`
- `POST /me/payments/{intentId}/returns/{returnId}/confirm` -> same detail
- `POST /me/payments/{intentId}/returns/{returnId}/reject` `{reason}` -> same detail
- Problems with a payment go through the existing order dispute (`reason: "price"` or `"other"`).

### Business (role business)
- `GET /partner/payment-settings` -> `{mode, commissionBps, canEdit, methods:[{kind, enabled,
  instructions|null}] (all five), collectors:[{specialistId, name, linked, canConfirm}]}` (OWNER, MANAGER)
- `PUT /partner/payment-settings` `{methods:[{kind, enabled, instructions|null}]}` (OWNER; >=1 enabled,
  instructions <= 500 chars) -> settings
- `PUT /partner/payment-settings/collectors/{specialistId}` `{canConfirm}` (OWNER) -> settings
- `GET /partner/payments?status=&from=YYYY-MM-DD&to=&limit=&offset=` -> `{total, awaitingConfirmation,
  receivedTenge, returnedTenge, commissionTenge, items:[{payment: Payment, serviceTitle,
  returns:[Return]}]}` (OWNER, MANAGER)
- `GET /partner/orders/{id}/payment` -> `OrderPayment` = `{mode, orderId, amountTenge|null, payable,
  canConfirm, methods:[Method], payment: Payment|null, returns:[Return], history:[HistoryEntry]}`
- `POST /partner/orders/{id}/payment/confirm` `{amountTenge, method}` -> `OrderPayment` (idempotent;
  409 `amount_mismatch`)
- `POST /partner/orders/{id}/payment/reject` `{reason}` -> `OrderPayment`
- `POST /partner/payments/{intentId}/returns` `{amountTenge, reason, method}`, header `Idempotency-Key`
  (UUID) -> `Return` (state `sent`)
- `POST /partner/payment-returns/{returnId}/send` `{method}` -> `Return`

### Pro (role pro)
- `GET /pro/jobs/{id}/payment` -> `OrderPayment` (`canConfirm` true only when the caller may confirm now: has the grant, not their own order, not paid; `returns` and
  `history` empty)
- `POST /pro/jobs/{id}/payment/confirm` `{amountTenge, method}` -> `OrderPayment` (403 `not_collector`)

### Control (role control, FINANCE_READ / FINANCE_WRITE)
- `GET /control/finance/payments` gains filters `mode`, `method`; rows gain `mode, method, confirmedByRole,
  confirmedAt, openReturns`; `summary` gains `awaitingConfirmation`
- `GET /control/finance/payments/{id}` gains `returns:[Return]`; timeline entries gain `actorRole`
- `POST /control/finance/payments/{id}/refund` `{amountTenge?, reason}` + `Idempotency-Key`: for a direct
  payment this creates a `requested` return (no money moves, status unchanged)
- `GET /control/finance/payment-returns?state=&limit=&offset=` -> `{total, items:[Return]}`
- `POST /control/finance/payment-returns/{returnId}/confirm|cancel` `{reason}` -> payment detail
- `GET /control/finance/payment-mode` -> `{mode, provider, commissionBps, onlineReady, blockers:[string]}`
  (blockers: `provider_not_configured`, `provider_is_test`, `owner_approval_missing`)
- `GET /control/finance/reconciliation` -> `{awaitingConfirmation:{count, amountTenge, oldestAt},
  unpaidCompleted:{count}, received:{count, amountTenge, byBusiness, bySpecialist}, rejected:{count},
  returnsRequested:{count, amountTenge}, returnsSent:{count, amountTenge}}`
- Dispute decision with `refundTenge` on a direct payment creates a requested return; the decision response
  gains `returnRequestedTenge` (and `refundedTenge` stays 0). Dispute payment block gains `mode`.

A Control reason (refund request, confirm or cancel a return) is non-blank, at most 300 characters.

Error codes: `payment_method_unavailable`, `amount_mismatch`, `invalid_state` (409), `self_confirmation`,
`not_collector`, `insufficient_role` (403), `payment_mode_direct` (409, saved cards in direct mode).

Booking events added: `payment_claimed`, `payment_confirmed`, `payment_rejected`,
`payment_return_requested`, `payment_return_sent`, `payment_return_rejected` (they appear in timelines and
notifications; apps need RU/KK/EN labels).

Business order/payment reads need FINANCE_READ (OWNER, MANAGER); STAFF and VIEWER get 403.

## Moving to a real PSP later
1. Implement `PaymentProvider` and its webhook mapping. Apps keep the same endpoints; they branch on `mode`.
2. Legal/contract work and owner approval (see PSP_SELECTION_KZ.md); configure provider and webhook secret.
3. Set `ZANGAR_PAYMENTS_MODE=online` and `ZANGAR_PAYMENTS_ONLINE_APPROVED=true`. New intents become online;
   paid orders stay paid; open direct payments finish directly. Commission stays 0 until separately decided.
4. Rollback: set the mode back to `direct`; history stays.
