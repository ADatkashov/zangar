# Screen 82 - No active orders
Round 1 compare image stored (capture pro82), same empty-state component as 81; not inspected separately. Status stays AUDITED.

# Inspected (round 1b)
Same empty-state component as 81/84: illustration, title, hint (and refresh where the list is reloadable); only the illustration is simplified compared with the reference artwork. Status stays AUDITED.

# Illustration round (2026-12-22, lib/ui/state_illustrations.dart)
The simplified glyph is replaced by a layered code-drawn illustration: clipboard with filled checks and a calendar tile on a mint blob (active variant). Drawn with CustomPaint on ZangarColors tokens (light/dark safe, decorative, excluded from semantics). Captures: before `compare-illustrations-round1.png`, after `compare-illustrations-round2.png` / `after-illustrations.png` (two compare rounds; round 2 adjusted size, bell scale and crop). Dark and 320 dp (kk, 2x text) checked via `test/state_illustrations_test.dart` capture (no overflow). Remaining deviations: the reference artwork is a raster illustration, ours is a simplified vector with the same layers (blob, paper card, accents); app header/search above the state and 2-line title wrap (shared ProCenteredState, not changed). Status unchanged (needs owner visual sign-off).

# Round 2 (2026-12-23, genuine re-compare; captures via test/design_shots_test.dart, 369x800 dp @2x)
Images: `round2-before.png` (ref | before | overlay), `round2-after-compare.png` (ref | after | overlay, 4th capture round), `round2-dark.png`, `round2-320.png` (320 dp, 2x text, kk).
Round 2 deltas found against the reference (measured on the side by side) and fixed: title 26 dp -> 22 dp (ref glyph width implies ~22); message 16 -> 15 dp with 1.4 line height; message-to-action gap 14 -> 32 dp (ref 35-45 dp); title-to-message gap 10 -> 14 dp; illustration scale (blob width ref ~230 dp, ours ~170 dp) raised from 214 to 240 dp (capped by FittedBox so 320 dp never overflows; not raised further because the app keeps its header/search block above the state and the title must stay on screen); the ref's full-width primary button 'Перейти к доступным заказам' is now a real control 'Перейти к новым заказам' (strings goToNewJobs RU/KK/EN) that switches to the Новые segment (the ref's tab 'Доступные' does not exist in this app); body text keeps the app wording (ref mentions the Доступные tab).
Remaining deltas: header/tabs differ (app-wide), search row and counter line, bottom bar (Профиль vs ref Доход tab), vector illustration. In the 320 dp / 2x text capture the state sits below the fold (header takes the viewport) and scrolls; no overflow.

## Final pass 2026-12-24: visual comparison PASSED
`compare-final.png` (reference | app, headless capture). Fixed: same as 81; the primary button is fully visible. Remaining: body text has no 'Доступные' tab wording (that tab does not exist), app-wide header/nav, vector illustration.
