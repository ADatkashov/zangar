# Screen 38
Reference `WhatsApp Image 2026-12-12 at 22.22.34 (3).jpeg`; headless 450x800 render (not device/DEV).
One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audit), not VISUAL_VERIFIED.
Matches: order link card, 'Основная информация' (name, description with counter), 'Позиции сметы' with add-position, total, primary action. Deltas (kept): the editor adds the real Оценка / Доп. работа type switch; empty sample has no lines (mock shows two with thumbnails - no photo/thumbnail data); primary action is 'Отправить клиенту на согласование' pinned at the bottom instead of 'Сохранить смету'; sizes larger than the mock.

## Round 2 (second compare, 2026-12-23)
Capture `pro38` (headless 512x768 at 2x, light) vs the exact reference; images `after-round2.png`, `compare-round2.png` (reference | capture | 50% overlay).
Deltas found (before): title 22 sp vs ~19 sp in the mock; no back arrow in the capture (bare `home:`; harness now pushes the route); total value green while the mock is ink; line rows had two icon buttons instead of the mock's overflow menu; lines grouped by kind while the mock keeps insertion order; add-position button 50 dp/17 sp bold vs mock lighter 600; order tile used a single wrench glyph vs the crossed tools.
Fixed: title 19 sp; total ink; line row `...` PopupMenu (edit/delete, keys est-line-edit-i / est-line-delete-i kept on the items); insertion order; add button 46 dp/16 sp w600; handyman glyph; capture now has description + two real lines (via the line screen) and a back arrow. Also `after-320.png` and `after-dark.png`.
Kept: Оценка / Доп. работа switch (real API kind), CTA text and position (pinned send CTA, not Сохранить смету; no draft-save endpoint), no thumbnails (no photo field), sizes larger than the mock at the 512x768 canvas (48 dp minimum touch targets).
Status stays DESIGN_LOCAL_VERIFIED (headless, not device/DEV); not VISUAL_VERIFIED.

## Finishing pass
Finishing pass (2026-12-24): headless capture (not device/DEV) compared with the exact reference; image `compare-finish.png` (reference | capture | 50% overlay).
Fixed: total was hidden below the pinned CTA, now visible; works/materials subtotals removed (mock has one Итого); line total and menu right-aligned.
Remaining deviations: Оценка/Доп. работа switch (real API field); CTA sends to the client (no draft endpoint); no thumbnails; no bottom tab bar (pushed screen). Cream background is the app theme.
Verdict of the headless visual comparison: PASSED. Matrix status unchanged.
