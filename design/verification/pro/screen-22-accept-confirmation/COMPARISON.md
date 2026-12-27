# Screen 22 - Assignment confirmation ("Назначен новый заказ")
Reference `WhatsApp Image 2026-12-12 at 22.22.31 (4).jpeg`; capture `capture confirm screens 22 28 30 32` (pro22), 450x800 headless render. ONE compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audited).
Matches: full-screen flow (not a dialog), intro text, order card with tile/number/title/pill, address and date rows, client comment block, Принять заказ + Отказаться.
Deltas (kept): "Ориентировочная стоимость" row omitted (no prices/earnings in the Pro MVP data model); tile icon is the app's tool icon; buttons pinned to the bottom instead of directly under the card; category line absent.

## Round 2 (compare-only, no code change)
Re-captured on current main headless 512x768 and compared against the original reference (`compare-round2.png`: ref | capture | overlay). Remaining deltas, all kept with reason: shared brand header is larger than the mock (shared chrome); no bottom navigation inside pushed screens; illustrations/photos/avatars are icon placeholders or absent (no data / no fake art); chat buttons absent (no messaging in Pro MVP); client full name/phone/rating never reach Pro; real order numbers/addresses differ from the mock text. Status unchanged: DESIGN_LOCAL_VERIFIED where it was, IMPLEMENTED screens stay below verified.

## Round 3 (no code change)
Re-captured on current main; the 22.2x title delta is the shared Pro sub-screen app bar (22 sp title on the back-arrow row, used by every pushed screen) - left unchanged because the shared chrome is out of this task's scope; recorded as kept. Price pill and service category/photo remain absent (no field in ProJob).

## Final pass
Reference vs current headless 512x768 capture (not a device/DEV run): `compare-final.png` (ref | capture | overlay).
PASSED headless visual comparison (with the deviations below). No code change.
Kept: no price row (no field); intro paragraph is not indented under the title and sits a little lower (minor, layout shared with screens 28/30/32); buttons pinned to the bottom; category line absent; tool icon instead of the faucet; no bell/bottom navigation on pushed screens.
