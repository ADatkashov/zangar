# Screen 42 - Sending the estimate to the client
Round 1 audit (reference vs capture pro41). Reference: order card, estimate PDF card with Просмотр and totals, send method choice (in-app chat / SMS / email), client comment (0/500), Отправить смету. App: estimate preview (order card, client name, address, date, line items, totals, disclaimer) with one action "Отправить клиенту на согласование" that submits the estimate for client approval through ZANGAR. Deviations kept by rule/API: no SMS/email/chat method choice (Pro must not hold client contacts; delivery is the platform approval flow), no PDF (no PDF endpoint), no client comment (no field in the estimate contract), and the app shows the client first name plus call/navigate shortcuts that the reference screen does not have. Status stays AUDITED.

## Round 2 (second compare, 2026-12-23)
Capture `pro41` (headless 512x768 at 2x, light) vs the exact reference; images `after-round2.png`, `compare-round2.png` (reference | capture | 50% overlay).
Round 2 compared the same preview capture against the send reference (fresh capture). The reference is a different screen (PDF card, channel choice, comment); the app has a single platform approval flow, so the earlier recorded deviations stand unchanged (no PDF, no SMS/email/chat choice, no client comment). No code change attributable to this screen; the shared preview improvements of screen 41 apply. Status stays AUDITED.
Status stays DESIGN_LOCAL_VERIFIED (headless, not device/DEV); not VISUAL_VERIFIED.

## Finishing pass
Finishing pass (2026-12-24): headless capture (not device/DEV) compared with the exact reference; image `compare-finish.png` (reference | capture | 50% overlay).
No change. The reference is a separate send screen (PDF card, channel chat/SMS/e-mail, comment).
Remaining deviations: Screen not implemented: no PDF endpoint, no contact channels, no comment field; the preview performs the send. Cream background is the app theme.
Verdict of the headless visual comparison: NOT PASSED. Matrix status unchanged.
