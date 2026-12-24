# Screen 43 - dedicated estimate screen
Reference as listed in the plan; capture `capture estimate detail 43 44 45` (pro43d), 450x800 headless render, light only (not device/DEV).
Round 1 (before): GAP - state existed only as a section of the job details (see compare-round1-before.png).
Round 2 (after): new EstimateDetailScreen opened from the estimate tile (Открыть смету): status banner, order row, estimate title/note, Состав сметы grouped Работы/Материалы with line qty x price = sum and subtotals, total, and Отменить смету for a pending estimate (existing withdraw).
Kept deviations: no estimate number, sent-time, timeline or items expander (API gives only id/kind/title/amount/note/status/lines); no Редактировать (a pending estimate is withdrawn and a new one created); banner has no clipboard illustration; table rows are two-line rows, not a 4-column table; order row shows the service only and is not a link.
Status DESIGN_LOCAL_VERIFIED (two compare rounds with real delta, but kept deviations below remain).

## Round 2 (second compare, 2026-12-23)
Capture `pro43d` (headless 512x768 at 2x, light) vs the exact reference; images `after-round2.png`, `compare-round2.png` (reference | capture | 50% overlay).
Deltas found (before): no back arrow in the capture; banner compact (40 dp icon, 16.5 sp) vs the mock's larger banner; order row showed only the service without order number and chevron; lines were two-line rows, not the mock's table; total was a plain white card.
Fixed: order link card (handyman tile, Заказ №..., service, chevron back to the job; number only when the job has one); Работы/Материалы as tables (Наименование / Кол-во / Цена / Сумма, grey header band, tinted subtotal band; below 340 dp qty x price folds under the name); tinted total band with ink value; banner 48 dp icon, 18/14.5 sp; AppBar title 19 sp. Tests: scroll to the cancel button, new 320 dp / 200 % / dark layout test.
Kept (data absent): estimate number, sent time, timeline, items expander, Редактировать, clipboard illustration; Отменить смету stays in the page flow (no pinned bar).
Status stays DESIGN_LOCAL_VERIFIED (headless, not device/DEV); not VISUAL_VERIFIED.

## Finishing pass
Finishing pass (2026-12-24): headless capture (not device/DEV) compared with the exact reference; image `compare-finish.png` (reference | capture | 50% overlay).
Pending state rebuilt to the mock order: banner, order card, summary card (pill, sum, expander, steps, note), pinned cancel.
Remaining deviations: No estimate number, sent times, menu, Редактировать (no endpoint) or illustration. Cream background is the app theme.
Verdict of the headless visual comparison: PASSED. Matrix status unchanged.
