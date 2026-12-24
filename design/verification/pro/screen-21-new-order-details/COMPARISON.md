# Screen 21 - New order details
Reference `WhatsApp Image 2026-12-12 at 22.22.30 (2).jpeg`; capture `capture job screens` (pro21), 450x800 headless render (not device/DEV). ONE compare round, no code change: status stays DESIGN_LOCAL_VERIFIED (re-audited), not VISUAL_VERIFIED.
Matches: banner "Новый назначенный заказ", order card (number, pill, title, client row with call, date/time, address row with chevron, map preview with "Открыть на карте", description), Принять / Отказаться.
Deltas (minor, kept): no category line (no API field); no chat button (no messaging in Pro MVP); card spacing slightly looser; real address/date/customer initials. Pro never receives the consumer's full name/phone (call goes through the platform).

## Round 2 (compare-only, no code change)
Re-captured on current main headless 512x768 and compared against the original reference (`compare-round2.png`: ref | capture | overlay). Remaining deltas, all kept with reason: shared brand header is larger than the mock (shared chrome); no bottom navigation inside pushed screens; illustrations/photos/avatars are icon placeholders or absent (no data / no fake art); chat buttons absent (no messaging in Pro MVP); client full name/phone/rating never reach Pro; real order numbers/addresses differ from the mock text. Status unchanged: DESIGN_LOCAL_VERIFIED where it was, IMPLEMENTED screens stay below verified.

## Final pass
Reference vs current headless 512x768 capture (not a device/DEV run): `compare-final.png` (ref | capture | overlay).
PASSED headless visual comparison (with the deviations below).
Fixed (major): Accept/Decline moved out of the card into the pinned bottom bar, so both are visible without scrolling; (minor) row hairlines, 80 dp map strip, tighter spacing.
Kept: no category line and no chat (no API / no messaging); map strip is a pin tile, not map art; shared brand header and title row (not the mock's centred variant); no bottom navigation on pushed screens; real data differs.
