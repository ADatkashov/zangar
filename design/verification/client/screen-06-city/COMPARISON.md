# Screen 6 — City picker (ref `11.09.51 (8).jpeg`) — headless render 400x800 @2x
Rounds: 3 (before c0 → c1 → c2). Before: hero too short (title overlapped skyline), wordmark small, tiles 74 dp with 8 dp padding, CTA 54 dp.
After: hero 292 dp (gem, wordmark 26, title 25, subtitle 14), search/current card/«Популярные города»/tiles (60 dp, 3 dp padding, thumb ≈40 %)/CTA 48 dp/«Выбрать позже» match ref positions within a few dp.
Kept deviations: no city photos (no licensed imagery / no photo field in `GET /me/geo/cities`) → gradient tiles with landmark icons; hero skyline is drawn shapes; tile order and names come from the server; CTA 48 dp (ref 44) for a11y; selected tile shows accent border.
Navigation: back button and system Back leave without saving (`_leave`), «Выбрать позже» same; Continue saves then pops(true).
Status: VISUAL_VERIFIED (headless).

## Second-round audit (2026-12-22, independent)
Capture: harness P2 city 400x800 @2x (`round2-30-current.png`, side by side `round2-30-reference-vs-current.png`). Result: no blocker/major. Minor: reference hero is a photo with a lavender wash (ours drawn skyline on flat tint); wordmark near-black vs navy; title/tile labels heavier in the ref (weight 800); selected popular tile shows an accent border (ref shows selection only in the current-city card; kept for a clear selected state). Photos/real hero absent by design (no licensed imagery / no photo field in GET /me/geo/cities). No code change. Rounds total: 2.
