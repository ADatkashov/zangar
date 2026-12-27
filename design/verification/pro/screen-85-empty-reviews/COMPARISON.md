# Screen 85 - No reviews
Round 1 compare image stored (capture pro85), not inspected separately. Status stays AUDITED.

# Inspected (round 1b)
Same empty-state component as 81/84: illustration, title, hint (and refresh where the list is reloadable); only the illustration is simplified compared with the reference artwork. Status stays AUDITED.

# Illustration round (2026-12-22, lib/ui/state_illustrations.dart)
The simplified glyph is replaced by a layered code-drawn illustration: review card (avatar, grey stars, bars) between leaves on a mint blob. Drawn with CustomPaint on ZangarColors tokens (light/dark safe, decorative, excluded from semantics). Captures: before `compare-illustrations-round1.png`, after `compare-illustrations-round2.png` / `after-illustrations.png` (two compare rounds; round 2 adjusted size, bell scale and crop). Dark and 320 dp (kk, 2x text) checked via `test/state_illustrations_test.dart` capture (no overflow). Remaining deviations: the reference artwork is a raster illustration, ours is a simplified vector with the same layers (blob, paper card, accents); app header/search above the state and 2-line title wrap (shared ProCenteredState, not changed). Status unchanged (needs owner visual sign-off).

# Round 2 (2026-12-23, genuine re-compare; captures via test/design_shots_test.dart, 369x800 dp @2x)
Images: `round2-before.png` (ref | before | overlay), `round2-after-compare.png` (ref | after | overlay, 4th capture round), `round2-dark.png`, `round2-320.png` (320 dp, 2x text, kk).
Round 2 deltas found against the reference (measured on the side by side) and fixed: title 26 dp -> 22 dp (ref glyph width implies ~22); message 16 -> 15 dp with 1.4 line height; message-to-action gap 14 -> 32 dp (ref 35-45 dp); title-to-message gap 10 -> 14 dp; illustration scale (blob width ref ~230 dp, ours ~170 dp) raised from 214 to 240 dp (capped by FittedBox so 320 dp never overflows; not raised further because the app keeps its header/search block above the state and the title must stay on screen).
Remaining deltas: page title 'Отзывы клиентов' vs ref 'Отзывы' (header variants), ref line breaks differ slightly. Vector illustration.

## Final pass 2026-12-24: visual comparison PASSED
`compare-final.png` (reference | app, headless capture). No change in this pass. Remaining: title 'Отзывы клиентов' (shared with the list, ref 61), back arrow not in the root capture, warm page token, vector illustration.
