# Payments design (stage 9)

Decision (owner, 2026-12-12): the client pays **after** confirming completion of the work — not at booking.
References: "Оплата заказа", "Способы оплаты", wallet/history tiles in Profile. Real PSP integration is a
separate owner-approved step; this document defines the contract so screens never need rework when a real
provider replaces the mock.

## Principles

- **Server is the money authority.** Amounts are integer tenge (the existing schema convention), computed
  server-side from the order's price snapshot / approved estimate total. The client never sends an amount.
- **Provider seam on the server.** `PaymentProvider` (Java interface in home-services) is the only place a
  PSP talks to: `createIntent`, `confirm`, `cancel`, `refund`, plus normalized webhook events. The Flutter
  app calls our REST API only; future PSP SDK/deeplink steps enter through a client adapter implementing
  the same app-side calls (`pay`, `cancel`, `refreshStatus`), so screens stay unchanged.
- **Mock is DEV/TEST only.** Selected by configuration (`zangar.payments.provider=mock`). Startup refuses
  `mock` outside DEV/TEST profiles; `prod` without a real provider refuses to create intents (honest
  "payment unavailable" error). A mock success is never presented as a real charge outside DEV/TEST, and
  DEV UI labels mock methods as test methods.
- **Idempotency everywhere.** Every intent creation and confirm carries an `Idempotency-Key`; repeated
  calls return the same intent/state. Webhook-shaped events are recorded even for the mock.

## Lifecycle integration

Order flow today: `completed` (master) → client confirms completion → review/dispute. With payments:

1. Master completes work and uploads evidence photos (unchanged).
2. Client opens "Результат работ", ticks "Работы выполнены качественно и без замечаний", confirms.
3. Server marks completion confirmed and enables payment for the final amount (snapshot or approved estimate).
4. Client taps "Оплатить" → payment screen (amount breakdown, service commission row, method list:
   Kaspi / Halyk / bank card / Apple Pay / Google Pay as provider-labelled mock methods in DEV).
5. Confirm → intent `SUCCEEDED` (mock happy path) → order shows "Оплачено", receipt row appears in order
   history and payment history; review remains available (already today).
6. Declined/pending/timeout → intent keeps its state, "Повторить оплату" retries with a new attempt on the
   same order; cancel releases the intent. An unpaid completed order stays visible with a pay CTA and can
   still be disputed (dispute resolution in Control may refund).
7. Refunds are initiated in Control (full or partial amount ≤ charged), executed through the same provider
   seam; the client sees refund status in payment history and order history. Mock refunds adjust ledger
   status only.

Commission: references show "Комиссия сервиса 0 ₸" — the row exists from day one. The rate is server
config `zangar.payments.commission-bps` (`ZANGAR_PAYMENTS_COMMISSION_BPS`, default 0, valid 0..10000):
commission = order amount × bps / 10000, rounded half-up to whole tenge, **snapshotted on the intent
at creation** (later config changes never rewrite existing intents). The client pays
`amount + commission`; the commission is ZANGAR platform revenue on top of the order amount —
it is not the PSP acquiring fee (a real PSP's fee, e.g. 2,5–3,9% in published KZ tariffs, is a
separate cost recorded by the future PSP adapter; see `docs/payments/PSP_SELECTION_KZ.md`).
Under the current contract a refund returns part of the order amount only; the commission is not
refunded (owner decision pending if that should change).

Settlement (simulated ledger, Flyway V25): when an intent succeeds, append-only legs are recorded —
`partner_payable` (+order amount, to the order's partner), `platform_commission` (+commission,
when > 0) — and a refund adds `partner_clawback`. Net partner payable = payable − clawbacks.
Control reads it via `GET /control/payments/{id}/settlement`. The ledger moves no money; a real
PSP/bank payout executes outside it later.

## Mock provider semantics (deterministic, test-only)

| Scenario | Trigger (mock only) | Result |
|---|---|---|
| Success | any saved mock method | `SUCCEEDED`, event `payment.succeeded` |
| Declined | method `mock-declined` (last4 `0002`) or confirm body `scenario=declined` in DEV | `FAILED` with `declined` code, event `payment.failed` |
| Pending | `scenario=pending` | `PROCESSING`; a later `refresh`/confirm settles to `SUCCEEDED` |
| Timeout | `scenario=timeout` | confirm times out client-side; intent stays `PROCESSING`, retry with same key returns same intent |
| Cancel | cancel before confirm | `CANCELLED` |
| Refund | Control `refund` (full) | `REFUNDED`; partial amount → `PARTIALLY_REFUNDED` with refunded total |
| Webhook shape | every transition appends a `payment_event` row mirroring a PSP webhook payload | same handler path a real PSP webhook will use |
| Signed webhook | `POST /payments/webhooks/{provider}` with HMAC header; replayed `eventId` is a no-op | amounts verified against the intent; bad signature 401, no secret configured 503 |

Saved mock methods are per-consumer rows (`mock` provider only): brand label, last4, default flag.
They are seeded lazily (Kaspi ••4587-style test entries) so DEV screens render real API data, not fixtures.

## Proposed schema (additive Flyway V21, fix-forward only)

- `payment_intent`: id uuid PK, order_id FK → booking_request (unique per order for the *active* attempt —
  enforce one non-terminal intent per order), consumer_subject, provider text (`mock` until a real PSP),
  provider_ref text, amount_tenge int ≥ 0, commission_tenge int ≥ 0 default 0, status text, currency `KZT`,
  idempotency_key unique per consumer, created_at/updated_at.
- `payment_event`: id, intent_id FK, type text (`payment.created|confirmed|failed|cancelled|refunded|...`),
  payload jsonb (provider-shaped, no secrets), created_at.
- `payment_method`: id, consumer_subject, provider, brand, last4, is_default, created_at (mock rows only
  until a PSP tokenization contract exists; real card data never touches our DB).
- Runtime role: least-privilege grants on the new tables + `check-runtime-grants` update, same pattern as V19.

## Proposed API (additive, API 1.26.0; ContractDriftTest recount)

Consumer (`ROLE_consumer`, owns the order):
- `POST /me/orders/{id}/payment-intents` — create/reuse the active intent (Idempotency-Key), amount from server.
- `GET /me/orders/{id}/payment` — latest intent summary for the order (404 `payment_not_found` until the first intent).
- `POST /me/payments/{intentId}/confirm` — confirm with the selected method (`paymentMethodId`, mock scenarios DEV-only).
- `POST /me/payments/{intentId}/cancel` — cancel a non-terminal intent.
- `GET /me/payments` — consumer payment history (intent + order number + status + refunded total).
- `GET /me/payment-methods`, `POST /me/payment-methods` (mock saved methods, DEV/TEST only), `DELETE /me/payment-methods/{id}`.

Control (`ROLE_control` + control audience):
- `POST /control/payments/{intentId}/refund` `{amountTenge?}` — full (omit) or partial refund; ≤ remaining.
- `GET /control/payments/{intentId}/settlement` — simulated settlement legs and net totals for an intent.

Provider webhook (machine-to-machine, no JWT): `POST /payments/webhooks/{provider}` under `/api/v1` —
header `X-Zangar-Signature: t=<unix>,v1=<HMAC-SHA256(secret, t + "." + rawBody)>`, 300 s tolerance,
constant-time compare. Normalized payload `{eventId, type, providerRef, amountTenge?, commissionTenge?}`
(`payment.succeeded|failed|cancelled|processing|refunded`; for `refunded`, `amountTenge` is the refund
amount). Amounts are verified against the stored intent; a replayed `eventId` is a no-op (unique index);
refunds arriving by webhook claw back the partner leg. Without `ZANGAR_PAYMENTS_WEBHOOK_SECRET` the
endpoint answers 503 `payment_webhook_not_configured`. A real PSP adapter verifies the PSP's own
signature first, then maps its callbacks into this shape.

Order/order-history responses gain payment summary fields (`paymentStatus`, `paidAmountTenge`,
`refundTotalTenge`) from a server aggregate — no client-side money math.

## Flutter surface (after backend)

- `PaymentApi` (orders-group adapter): intents/confirm/cancel/history/methods; screens: Pay (breakdown +
  methods + pay button), Payment methods (saved list, default radio, add mock card), Payment history,
  receipt row in order history, refund status chips. All states per CLIENT_IMPLEMENTATION_MATRIX rules:
  loading/skeleton, empty history, error/retry, declined/pending inline states, RU/KK/EN, light/dark,
  320dp/200% overflow suites.
- Golden/widget tests per screen + wire-contract tests; emulator capture with the DEV mock flows
  (success + declined) using the existing capture workflow flags pattern.

## Explicitly out of scope here

- Real PSP contracts, acquiring, Apple/Google Pay certification, fiscal receipts (ОФД), executing real
  payouts to partners, wallet top-up and ZANGAR Plus (business decisions; wallet can reuse intents later).
  The simulated settlement ledger above is accounting only. Provider selection research (Kaspi, Halyk
  ePay, Freedom Pay, Woopkassa, Stripe, PayBox), verified tariffs and the owner action list live in
  `docs/payments/PSP_SELECTION_KZ.md`.
- PROD: payments stay unavailable until a real provider is configured and legally cleared.
