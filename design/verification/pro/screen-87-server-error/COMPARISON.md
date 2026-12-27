# Screen 87 - Server error
Round 1 audit (capture pro87). Same composition: server illustration with alert, title, hint, Повторить; app keeps the orders header above; illustration simplified; reference shows a support (headset) icon in the header, not offered. Status stays AUDITED.

# Illustration round (2026-12-22, lib/ui/state_illustrations.dart)
The simplified glyph is replaced by a layered code-drawn illustration: server rack on a grey blob with a red alert triangle and red sparkles. Drawn with CustomPaint on ZangarColors tokens (light/dark safe, decorative, excluded from semantics). Captures: before `compare-illustrations-round1.png`, after `compare-illustrations-round2.png` / `after-illustrations.png` (two compare rounds; round 2 adjusted size, bell scale and crop). Dark and 320 dp (kk, 2x text) checked via `test/state_illustrations_test.dart` capture (no overflow). Remaining deviations: the reference artwork is a raster illustration, ours is a simplified vector with the same layers (blob, paper card, accents); app header/search above the state and 2-line title wrap (shared ProCenteredState, not changed). Status unchanged (needs owner visual sign-off).

# Round 2 (2026-12-23, genuine re-compare; captures via test/design_shots_test.dart, 369x800 dp @2x)
Images: `round2-before.png` (ref | before | overlay), `round2-after-compare.png` (ref | after | overlay, 4th capture round), `round2-dark.png`, `round2-320.png` (320 dp, 2x text, kk).
Round 2 deltas found against the reference (measured on the side by side) and fixed: title 26 dp -> 28 dp (ref glyph width implies ~28); message 16 -> 15 dp with 1.4 line height; message-to-action gap 14 -> 32 dp (ref 35-45 dp); title-to-message gap 10 -> 14 dp; illustration scale (blob width ref ~230 dp, ours ~170 dp) raised from 214 to 240 dp (capped by FittedBox so 320 dp never overflows; not raised further because the app keeps its header/search block above the state and the title must stay on screen).
Remaining deltas: illustration (grey server stack with a red alert) close but vector; ref rack is lighter lavender-grey; header/tabs/search above the state; bottom bar differs.

## Final pass 2026-12-24: visual comparison PASSED
`compare-final.png` (reference | app, headless capture). Fixed (was a blocker on Home): a 5xx showed the generic 'could not load' page; Home now shows the server-error state of the reference. Other errors keep the neutral retry page. Remaining: no headset icon in the header, brand mark, vector illustration.
