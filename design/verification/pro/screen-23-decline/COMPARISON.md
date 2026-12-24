# Screen 23 - Decline assignment
Reference `WhatsApp Image 2026-12-12 at 22.22.31 (3).jpeg`; capture `capture job screens` (pro23), 450x800 headless render. ONE compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audited).
Matches: title, "Отказаться от заказа?" hero, order summary card, required reason select, comment field, red "Отказаться от заказа" + Отмена, unsaved-form guard.
Deltas (kept): the red button is disabled until a reason is chosen (business rule; the mock shows it enabled); comment limit 240 (server limit) vs 500 in the mock; fields slightly taller.

## Round 2 (compare-only, no code change)
Re-captured on current main headless 512x768 and compared against the original reference (`compare-round2.png`: ref | capture | overlay). Remaining deltas, all kept with reason: shared brand header is larger than the mock (shared chrome); no bottom navigation inside pushed screens; illustrations/photos/avatars are icon placeholders or absent (no data / no fake art); chat buttons absent (no messaging in Pro MVP); client full name/phone/rating never reach Pro; real order numbers/addresses differ from the mock text. Status unchanged: DESIGN_LOCAL_VERIFIED where it was, IMPLEMENTED screens stay below verified.

## Round 3 (code change)
Round-3 captures: before (`before-round3.png`), after (`after-round3.png`, `after-round3-320.png`, `after-round3-dark.png`), side by side `compare-round3.png` (ref | capture | overlay). Two rounds: first capture exposed the title and button deltas, second capture after the fix confirms them.
Fixed: hero title 21 -> 25 sp (matches the mock's weight/size); the red decline button now keeps the red identity of the mock when a reason is not chosen yet (muted red, still disabled - the reason stays required by the backend contract) and is full red once a reason is chosen; Cancel is a white outlined button like the mock instead of a filled grey one.
Kept: comment limit 240 (server limit, counter shows 0 / 240, the mock's 500 is not copied); shared brand header and missing bottom navigation; order card keeps the real status pill and white card; no photo/avatar data.

## Final pass
Reference vs current headless 512x768 capture (not a device/DEV run): `compare-final.png` (ref | capture | overlay).
PASSED headless visual comparison (with the deviations below).
Fixed (minor): grey order card with compact address/date lines as on the reference; shorter reason field; order number and service wrap instead of truncating at 320 dp / 200 %.
Kept: no outer white card around the whole form; taller comment field; 240 limit (server); confirm stays disabled until a reason is chosen; no bell/bottom navigation.
