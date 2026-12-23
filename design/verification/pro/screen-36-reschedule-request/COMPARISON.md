# Screen 36 - Reschedule request
Reference `WhatsApp Image 2026-12-12 at 22.22.33 (5).jpeg`; capture `capture job screens` (pro36), 450x800 headless render. One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audit).
Matches: title/subtitle, order card with tile/number/title/pill/address/current time, new date and time pickers, reason field with counter, Отправить запрос + Отмена.
Deltas (kept): second picker is "Время начала" (start time; the API takes a start, not an interval); reason is optional (server rule) and the sample is empty; sizes larger than the mock.

## Round 2 (compare-only, no code change)
Re-captured on current main headless 512x768 and compared against the original reference (`compare-round2.png`: ref | capture | overlay). Remaining deltas, all kept with reason: shared brand header is larger than the mock (shared chrome); no bottom navigation inside pushed screens; illustrations/photos/avatars are icon placeholders or absent (no data / no fake art); chat buttons absent (no messaging in Pro MVP); client full name/phone/rating never reach Pro; real order numbers/addresses differ from the mock text. Status unchanged: DESIGN_LOCAL_VERIFIED where it was, IMPLEMENTED screens stay below verified.
