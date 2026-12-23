# Screen 23 - Decline assignment
Reference `WhatsApp Image 2026-12-12 at 22.22.31 (3).jpeg`; capture `capture job screens` (pro23), 450x800 headless render. ONE compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audited).
Matches: title, "Отказаться от заказа?" hero, order summary card, required reason select, comment field, red "Отказаться от заказа" + Отмена, unsaved-form guard.
Deltas (kept): the red button is disabled until a reason is chosen (business rule; the mock shows it enabled); comment limit 240 (server limit) vs 500 in the mock; fields slightly taller.

## Round 2 (compare-only, no code change)
Re-captured on current main headless 512x768 and compared against the original reference (`compare-round2.png`: ref | capture | overlay). Remaining deltas, all kept with reason: shared brand header is larger than the mock (shared chrome); no bottom navigation inside pushed screens; illustrations/photos/avatars are icon placeholders or absent (no data / no fake art); chat buttons absent (no messaging in Pro MVP); client full name/phone/rating never reach Pro; real order numbers/addresses differ from the mock text. Status unchanged: DESIGN_LOCAL_VERIFIED where it was, IMPLEMENTED screens stay below verified.
