# Screen 31
Reference `WhatsApp Image 2026-12-12 at 22.22.33 (4).jpeg`; headless 450x800 render (not device/DEV). One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audit), not VISUAL_VERIFIED.
Matches: 'На месте' hero with house illustration, stepper, order/address/client rows, Начать работу. Deltas (kept): the mock's single flat list is rendered as separate cards; call only (no chat); no district line; bottom action label shorter.

## Round 2 (compare-only, no code change)
Re-captured on current main headless 512x768 and compared against the original reference (`compare-round2.png`: ref | capture | overlay). Remaining deltas, all kept with reason: shared brand header is larger than the mock (shared chrome); no bottom navigation inside pushed screens; illustrations/photos/avatars are icon placeholders or absent (no data / no fake art); chat buttons absent (no messaging in Pro MVP); client full name/phone/rating never reach Pro; real order numbers/addresses differ from the mock text. Status unchanged: DESIGN_LOCAL_VERIFIED where it was, IMPLEMENTED screens stay below verified.

## Round 3 (2026-12-24)
`compare-round3.png`: reference | headless 512x768 capture (not device/DEV). Visual comparison: **PASSED**. This section supersedes the notes above where they differ.
Changed: Header is the order number; stepper removed (the mock has none); one flat card: service and status, client with call, address with map, planned time, note; action label is Начать выполнение работ.
Remaining: No service category line. The price and photo blocks (real features, absent from the mock) follow below the fold. Illustration is code-drawn.
Deviations common to these screens: shared brand header is larger than the mock; pushed screens have no bottom navigation, overflow menu or bell; no district line (not in the job contract); no chat or WhatsApp (no messaging in the Pro MVP).
