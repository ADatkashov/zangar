# Direct payment block and receipt confirmation (ADR 019)

**No owner reference shows payment.** None of the files in `design/home-services/pro/` has a payment block or a
receipt-confirmation screen, so there is no reference comparison and no conformance status is claimed. The
composition is borrowed from ref 54 (full-screen confirmation: order card with pill, summary, amber notice, two
actions) and ref 55 (card with the large emerald total).

Evidence (headless harness, fixtures, not a device or a live backend):
`ZANGAR_SHOTS=... flutter test test/design_shots_test.dart --plain-name 'capture direct payment states'`

- `light.jpg`: job details (may confirm), confirmation screen, confirmed by the business, completion screen scrolled
- `dark.jpg`: the same states in dark theme
- `kk-320-200.jpg`: 320 dp, 200 % text, Kazakh

## Rounds

| Round | Finding | Severity | Fix |
|---|---|---|---|
| 1 | Completion screen: a card between summary and buttons pushed «К заказам» off screen (ref 55 composition) | significant | block moved below the two actions |
| 1 | Job details: status and confirm button below the fold | significant | block moved under the progress bar, above order details |
| 1 | Confirmation at 320 dp / 200 %: pinned actions left a sliver of content | significant | at text scale above 1.3 the actions end the scrolled content |
| 2 | None open for the payment UI | | |

## Deviations

| What | Why |
|---|---|
| Ref 55 has an extra block below its actions | payment status must be visible on the finished order (ADR 019) |
| Ref 55 total shows the server payment amount when known, not the local sum of estimates | amount is server-computed; two different totals must not appear |
| Completed job details show the payment card before the order card | it is the only thing still open on the job |

Seen in the 320 dp / 200 % captures and not changed here (predates this work): progress-step labels are truncated
and the job-details title wraps mid-word.
