# Screen 84 - No notifications
Round 1 compare image stored (capture pro84; dark and 320 variants exist), not inspected separately. Status stays AUDITED.

# Inspected (round 1b)
Same composition (back + title, bell illustration, title, hint). Deviations: brand header above the title, smaller flat bell instead of the cloud illustration, no bottom nav on this pushed screen (reference shows a 5-tab nav variant with Уведомления; first-variant 4-tab nav kept). Status stays AUDITED.

# Illustration round (2026-12-22, lib/ui/state_illustrations.dart)
The simplified glyph is replaced by a layered code-drawn illustration: bell with clouds and sparkles on a mint blob. Drawn with CustomPaint on ZangarColors tokens (light/dark safe, decorative, excluded from semantics). Captures: before `compare-illustrations-round1.png`, after `compare-illustrations-round2.png` / `after-illustrations.png` (two compare rounds; round 2 adjusted size, bell scale and crop). Dark and 320 dp (kk, 2x text) checked via `test/state_illustrations_test.dart` capture (no overflow). Remaining deviations: the reference artwork is a raster illustration, ours is a simplified vector with the same layers (blob, paper card, accents); app header/search above the state and 2-line title wrap (shared ProCenteredState, not changed). Status unchanged (needs owner visual sign-off).

# Round 2 (2026-12-23, genuine re-compare; captures via test/design_shots_test.dart, 369x800 dp @2x)
Images: `round2-before.png` (ref | before | overlay), `round2-after-compare.png` (ref | after | overlay, 4th capture round), `round2-dark.png`, `round2-320.png` (320 dp, 2x text, kk).
Round 2 deltas found against the reference (measured on the side by side) and fixed: title 26 dp -> 26 dp (ref glyph width implies ~26); message 16 -> 15 dp with 1.4 line height; message-to-action gap 14 -> 32 dp (ref 35-45 dp); title-to-message gap 10 -> 14 dp; illustration scale (blob width ref ~230 dp, ours ~170 dp) raised from 214 to 240 dp (capped by FittedBox so 320 dp never overflows; not raised further because the app keeps its header/search block above the state and the title must stay on screen); the empty branch now renders through ProCenteredState (same spacing system as the other states) instead of a one-off Column.
Remaining deltas: ref illustration is a 3D-style bell with clouds, ours is a 2D vector bell; page header uses the Pro logo bar plus a back arrow title row; title looks lighter than the ref glyph weight. Text size 26 dp vs ref ~28-30 dp (kept at the shared default).

## Final pass 2026-12-24: visual comparison PASSED
`compare-final.png` (reference | app, headless capture). Fixed: title size 26 to 22; bell has a ring handle instead of a dot. Remaining: brand header above the title (screen 15 variant), no bottom nav on the pushed page, flat vector bell, warm page token.
