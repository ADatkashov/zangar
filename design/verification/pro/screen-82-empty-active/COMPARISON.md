# Screen 82 - No active orders
Round 1 compare image stored (capture pro82), same empty-state component as 81; not inspected separately. Status stays AUDITED.

# Inspected (round 1b)
Same empty-state component as 81/84: illustration, title, hint (and refresh where the list is reloadable); only the illustration is simplified compared with the reference artwork. Status stays AUDITED.

# Illustration round (2026-12-22, lib/ui/state_illustrations.dart)
The simplified glyph is replaced by a layered code-drawn illustration: clipboard with filled checks and a calendar tile on a mint blob (active variant). Drawn with CustomPaint on ZangarColors tokens (light/dark safe, decorative, excluded from semantics). Captures: before `compare-illustrations-round1.png`, after `compare-illustrations-round2.png` / `after-illustrations.png` (two compare rounds; round 2 adjusted size, bell scale and crop). Dark and 320 dp (kk, 2x text) checked via `test/state_illustrations_test.dart` capture (no overflow). Remaining deviations: the reference artwork is a raster illustration, ours is a simplified vector with the same layers (blob, paper card, accents); app header/search above the state and 2-line title wrap (shared ProCenteredState, not changed). Status unchanged (needs owner visual sign-off).
