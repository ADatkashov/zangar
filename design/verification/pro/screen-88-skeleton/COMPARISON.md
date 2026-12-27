# Screen 88 - Skeleton
Round 1 audit (capture pro88). Skeleton blocks match in structure (banner, four tiles with captions, list rows). Deviation: the reference is shown inside a device frame; app skeleton runs without the brand header spacing. Status stays AUDITED.

# Round 2 (2026-12-23, genuine re-compare; captures via test/design_shots_test.dart, 369x800 dp @2x)
Images: `round2-before.png` (ref | before | overlay), `round2-after-compare.png` (ref | after | overlay, 4th capture round), `round2-dark.png`, `round2-320.png` (320 dp, 2x text, kk).
Round 2 deltas found against the reference (measured on the side by side) and fixed: title 26 dp -> n/a dp (ref glyph width implies ~n/a); message 16 -> 15 dp with 1.4 line height; message-to-action gap 14 -> 32 dp (ref 35-45 dp); title-to-message gap 10 -> 14 dp; illustration scale (blob width ref ~230 dp, ours ~170 dp) raised from 214 to 240 dp (capped by FittedBox so 320 dp never overflows; not raised further because the app keeps its header/search block above the state and the title must stay on screen); skeleton rebuilt to the ref structure: rounded hero block with a pill bar, four rounded icon tiles with caption bars (no card boxes), list rows as soft cards with a 64 dp thumbnail and three bars (previously square bars with no row cards).
Remaining deltas: ref frame is a device mockup photo with a bell chip in the header and a lighter blue-grey skeleton colour; ours uses the design-system skeleton token (warm beige in light theme), ref has 4 rows visible vs our 3 (viewport), tile spacing slightly narrower in ref.

## Final pass 2026-12-24: visual comparison PASSED
`compare-final.png` (reference | app, headless capture). Fixed: four list rows. Remaining: design-system skeleton colour (warm) instead of blue-grey; reference device frame.
