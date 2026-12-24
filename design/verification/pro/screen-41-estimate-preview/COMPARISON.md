# Screen 41
Reference `WhatsApp Image 2026-12-12 at 22.22.35 (2).jpeg`; headless 450x800 render (not device/DEV).
One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audit), not VISUAL_VERIFIED.
Matches: order card with client/address/date, works-and-materials list, totals block, note, Отправить клиенту на согласование. Deltas (kept): call only (no chat), tile icons by type instead of per-item photos/descriptions (no API fields), cost split shows real materials total.

## Round 2 (second compare, 2026-12-23)
Capture `pro41` (headless 512x768 at 2x, light) vs the exact reference; images `after-round2.png`, `compare-round2.png` (reference | capture | 50% overlay).
Deltas found (before): AppBar title at theme size (about 25% wider than the mock) and no back arrow in the capture; per-line tiles green while the mock uses neutral grey tiles; navigate action drew a navigation arrow instead of the paper plane; header tile single wrench glyph; rows taller than the mock so the disclaimer was cut off at 768 dp.
Fixed: title 19 sp (2 lines allowed at 320 dp); line tiles neutral grey with muted icon; near_me (paper plane) glyph; handyman header glyph; tighter fact/line/total padding; capture pushed so the back arrow shows.
Kept: call only (no chat in Pro), no per-line description or photo (no API fields), date shown in long form, disclaimer still below the fold at 768 dp (list scrolls).
Status stays DESIGN_LOCAL_VERIFIED (headless, not device/DEV); not VISUAL_VERIFIED.

## Finishing pass
Finishing pass (2026-12-24): headless capture (not device/DEV) compared with the exact reference; image `compare-finish.png` (reference | capture | 50% overlay).
Compacted spacing so the disclaimer is fully visible.
Remaining deviations: Call only (no chat); kind icons instead of per-line descriptions/photos. Cream background is the app theme.
Verdict of the headless visual comparison: PASSED. Matrix status unchanged.
