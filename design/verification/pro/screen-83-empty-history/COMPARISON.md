# Screen 83 - Empty history
Round 1 compare image stored (capture pro83), same component as 81; not inspected separately. Status stays AUDITED.

# Inspected (round 1b)
Same empty-state component as 81/84: illustration, title, hint (and refresh where the list is reloadable); only the illustration is simplified compared with the reference artwork. Status stays AUDITED.

# Illustration round (2026-12-22, lib/ui/state_illustrations.dart)
The simplified glyph is replaced by a layered code-drawn illustration: calendar with rings, day grid and a clock on a mint blob (history variant). Drawn with CustomPaint on ZangarColors tokens (light/dark safe, decorative, excluded from semantics). Captures: before `compare-illustrations-round1.png`, after `compare-illustrations-round2.png` / `after-illustrations.png` (two compare rounds; round 2 adjusted size, bell scale and crop). Dark and 320 dp (kk, 2x text) checked via `test/state_illustrations_test.dart` capture (no overflow). Remaining deviations: the reference artwork is a raster illustration, ours is a simplified vector with the same layers (blob, paper card, accents); app header/search above the state and 2-line title wrap (shared ProCenteredState, not changed). Status unchanged (needs owner visual sign-off).

# Round 2 (2026-12-23, genuine re-compare; captures via test/design_shots_test.dart, 369x800 dp @2x)
Images: `round2-before.png` (ref | before | overlay), `round2-after-compare.png` (ref | after | overlay, 4th capture round), `round2-dark.png`, `round2-320.png` (320 dp, 2x text, kk).
Round 2 deltas found against the reference (measured on the side by side) and fixed: title 26 dp -> 22 dp (ref glyph width implies ~22); message 16 -> 15 dp with 1.4 line height; message-to-action gap 14 -> 32 dp (ref 35-45 dp); title-to-message gap 10 -> 14 dp; illustration scale (blob width ref ~230 dp, ours ~170 dp) raised from 214 to 240 dp (capped by FittedBox so 320 dp never overflows; not raised further because the app keeps its header/search block above the state and the title must stay on screen); title/body keep the existing shared strings 'История пуста' / 'Выполненные заказы появятся здесь.' (ref: 'История заказов пуста', 'Здесь будут отображаться все ваши завершённые заказы.') - changing them would alter the tested Orders history copy.
Remaining deltas: ref is a pushed page with back arrow and 'История' bottom tab; in the app it is the History segment inside Orders (header/tabs/search above). Wording differs (see above). Vector illustration.

## Final pass 2026-12-24: visual comparison PASSED
`compare-final.png` (reference | app, headless capture). Fixed: title 'История заказов пуста' and body (RU/KK/EN, includes cancelled orders); search/heading block removed. Remaining: History is a segment of Orders, not a pushed page with back arrow; extra real 'Обновить' button; vector illustration.
