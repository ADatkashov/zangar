# Screen 28
Reference `WhatsApp Image 2026-12-12 at 22.22.32 (4).jpeg`; headless 450x800 render (not device/DEV). One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audit), not VISUAL_VERIFIED.
Matches: full-screen confirmation, question, route illustration, order card (address, planned time, distance/time with Открыть маршрут), Подтвердить выезд + Отмена. Deltas (kept): vector car/pin instead of the mock's van illustration; no district line; buttons pinned to bottom; no overflow menu.

## Round 2 (compare-only, no code change)
Re-captured on current main headless 512x768 and compared against the original reference (`compare-round2.png`: ref | capture | overlay). Remaining deltas, all kept with reason: shared brand header is larger than the mock (shared chrome); no bottom navigation inside pushed screens; illustrations/photos/avatars are icon placeholders or absent (no data / no fake art); chat buttons absent (no messaging in Pro MVP); client full name/phone/rating never reach Pro; real order numbers/addresses differ from the mock text. Status unchanged: DESIGN_LOCAL_VERIFIED where it was, IMPLEMENTED screens stay below verified.

## Round 3 (code change)
Captures: `after-round3.png`, `after-round3-320.png`, `after-round3-dark.png`, `compare-round3.png`.
Fixed: the icon placeholder hero is replaced by code-drawn art (lib/ui/trip_illustration.dart: skyline, hills, trees, van, route curve and pin on design-system primary tints, no raster asset, light/dark safe).
Kept: no distance/time value (the route screen computes it from the device location, the job contract has none: the row keeps its 'Открыть маршрут' action only); the art is stylised, not the photo-like render of the mock.

## Round 4 (2026-12-24)
`compare-round4.png`: reference | headless 512x768 capture (not device/DEV). Visual comparison: **PASSED**. This section supersedes the notes above where they differ.
Changed: Added the service title under the order number, row hairlines and a heavier question line.
Remaining: Distance and travel time are absent (not in the contract; the row keeps Открыть маршрут); illustration is code-drawn, not the mock render.
Deviations common to these screens: shared brand header is larger than the mock; pushed screens have no bottom navigation, overflow menu or bell; no district line (not in the job contract); no chat or WhatsApp (no messaging in the Pro MVP).
