# Screen 84 - No notifications
Round 1 compare image stored (capture pro84; dark and 320 variants exist), not inspected separately. Status stays AUDITED.

# Inspected (round 1b)
Same composition (back + title, bell illustration, title, hint). Deviations: brand header above the title, smaller flat bell instead of the cloud illustration, no bottom nav on this pushed screen (reference shows a 5-tab nav variant with Уведомления; first-variant 4-tab nav kept). Status stays AUDITED.

# Illustration round (2026-12-22, lib/ui/state_illustrations.dart)
The simplified glyph is replaced by a layered code-drawn illustration: bell with clouds and sparkles on a mint blob. Drawn with CustomPaint on ZangarColors tokens (light/dark safe, decorative, excluded from semantics). Captures: before `compare-illustrations-round1.png`, after `compare-illustrations-round2.png` / `after-illustrations.png` (two compare rounds; round 2 adjusted size, bell scale and crop). Dark and 320 dp (kk, 2x text) checked via `test/state_illustrations_test.dart` capture (no overflow). Remaining deviations: the reference artwork is a raster illustration, ours is a simplified vector with the same layers (blob, paper card, accents); app header/search above the state and 2-line title wrap (shared ProCenteredState, not changed). Status unchanged (needs owner visual sign-off).
