# ADR-019: Direct Payment Mode (client pays the business, 0% commission)

Status: accepted (owner request, 2026-12-25)

## Context
No payment provider is contracted. Until one is, the client pays the business partner directly after confirming the work, ZANGAR
never takes, holds or moves money, and it takes no commission. The existing provider seam, intent lifecycle and settlement ledger
must survive so that a real PSP can be added later without rewriting the apps or losing history.

## Decision
1. **A mode, not a fake provider.** `zangar.payments.mode` is `direct` (default) or `online`. Direct payments do not go through
   `PaymentProvider`; the mock stays DEV/TEST only. `online` with a non-mock provider starts only with a configured provider and
   `zangar.payments.online-approved=true` (owner approval); otherwise startup fails.
2. **The mode is stored on every payment** (`payment_intent.mode`). Switching modes changes no history and never asks to pay a paid
   order again.
3. **Only a person on the receiving side marks an order paid.** The client's "I paid" moves the payment to `processing`. An OWNER or
   MANAGER, or a specialist the owner named, confirms or rejects. Nobody confirms payment of their own order. A confirmation is a
   statement, never a bank verification, and every app says so.
4. **Commission is 0 by construction**: database constraints force commission 0 and provider `direct` on direct rows, and no
   settlement legs are written, whatever tariffs, promos or `commission-bps` say.
5. **History is append-only.** Database triggers forbid changing the terms of a payment, un-paying it and rewriting payment events or
   payment settings audit rows.
6. **Money back is manual.** A return is a record with states requested, sent, confirmed, rejected, cancelled. `refunded_tenge` grows
   only on confirmed. Control and dispute decisions create requests; they move nothing.

API contract and lifecycle: `docs/payments/DIRECT_PAYMENT.md`.

## Consequences
- The fiscal receipt is the partner's obligation; ZANGAR issues none.
- ZANGAR cannot prove that money moved. Disagreements go through the order dispute, and Control shows who recorded what.
- Moving to a PSP: implement `PaymentProvider` and its webhooks, obtain owner approval, set the two settings. Rollback is setting the
  mode back to `direct`.
