# Screen 44 - dedicated estimate screen
Reference as listed in the plan; capture `capture estimate detail 43 44 45` (pro44d), 450x800 headless render, light only (not device/DEV).
Round 1 (before): GAP - state existed only as a section of the job details (see compare-round1-before.png).
Round 2 (after): new EstimateDetailScreen opened from the estimate tile (Открыть смету): status banner, order row, estimate title/note, Состав сметы grouped Работы/Материалы with line qty x price = sum and subtotals, total, and Отменить смету for a pending estimate (existing withdraw).
Kept deviations: no 'Согласовано' time or client card (not in the API; client name is hidden by rule); no 'Смета подтверждена' footer button; estimate number absent.
Status DESIGN_LOCAL_VERIFIED (two compare rounds with real delta, but kept deviations below remain).

## Round 2 (second compare, 2026-12-23)
Capture `pro44d` (headless 512x768 at 2x, light) vs the exact reference; images `after-round2.png`, `compare-round2.png` (reference | capture | 50% overlay).
Same changes as screen 43 (shared EstimateDetailScreen). The approved capture now matches the mock's composition: green banner, order card, grouped table sections with tinted subtotals, tinted total band.
Kept (data absent): 'Согласовано' time, client tile (client name is not shown on this screen by rule), 'Смета подтверждена' footer (status, not an action - no fake control), estimate number.
Status stays DESIGN_LOCAL_VERIFIED (headless, not device/DEV); not VISUAL_VERIFIED.

## Finishing pass
Finishing pass (2026-12-24): headless capture (not device/DEV) compared with the exact reference; image `compare-finish.png` (reference | capture | 50% overlay).
Denser tables, column header no longer wraps, client tile from real customerName.
Remaining deviations: No estimate number, approval time, menu; no "Смета подтверждена" footer (it would be a dead control). Cream background is the app theme.
Verdict of the headless visual comparison: PASSED. Matrix status unchanged.
