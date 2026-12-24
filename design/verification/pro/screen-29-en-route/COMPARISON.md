# Screen 29
Reference `WhatsApp Image 2026-12-12 at 22.22.33 (3).jpeg`; headless 450x800 render (not device/DEV). One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audit), not VISUAL_VERIFIED.
Matches: status banner with ETA chip, 5-step stepper with real timestamps, map with route/distance chip, order card, primary action. Deltas (kept): the mock's flat address/visit-time/comment list and 3-button action row (navigate/call/write) are split into cards with one bottom action 'Я на месте'; no chat/write (no messaging in MVP), no district line; consumer name/phone hidden; map tiles absent in headless render.

## Round 2 (compare-only, no code change)
Re-captured on current main headless 512x768 and compared against the original reference (`compare-round2.png`: ref | capture | overlay). Remaining deltas, all kept with reason: shared brand header is larger than the mock (shared chrome); no bottom navigation inside pushed screens; illustrations/photos/avatars are icon placeholders or absent (no data / no fake art); chat buttons absent (no messaging in Pro MVP); client full name/phone/rating never reach Pro; real order numbers/addresses differ from the mock text. Status unchanged: DESIGN_LOCAL_VERIFIED where it was, IMPLEMENTED screens stay below verified.

## Round 3 (code change)
Captures: `after-round3.png`, `after-round3-320.png` (stress capture: 200% text, KK), `after-round3-dark.png`, `compare-round3.png`.
Fixed: the route block (taller map panel opening the real route screen) sits above the order card and is followed by an action row 'Открыть навигацию' + 'Позвонить'. Navigation uses the existing directions channel with the real street/coordinates; call uses the existing platform-mediated call session (no consumer phone is displayed). The duplicate text link in the details card is removed for this state. Row stacks vertically below 360 dp or at large text.
Kept/absent: 'Написать' (no consumer chat in Pro MVP); live route polyline, ETA chip and distance in the status card (need device-location routing, not in the job contract: shown only on the route screen); map panel is a pin tile, not a rendered basemap; address/visit time/comment live in the order card below the fold and the primary 'Я на месте' action stays pinned at the bottom (state machine).

## Round 4 (2026-12-24)
`compare-round4.png`: reference | headless 512x768 capture (not device/DEV). Visual comparison: **NOT passed**. This section supersedes the notes above where they differ.
Changed: Header is the order number; one flat card (address, planned time, note) above the navigate/call row, as in the mock; the separate order card and future step times are gone.
Remaining: Map panel is a pin tile, not a basemap with a route; ETA and distance are absent (need device-location routing). Visit time shows the real slot; no copy-address icon. Problem report card stays below the fold.
Deviations common to these screens: shared brand header is larger than the mock; pushed screens have no bottom navigation, overflow menu or bell; no district line (not in the job contract); no chat or WhatsApp (no messaging in the Pro MVP).
