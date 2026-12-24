# Screen 35 - Report a problem
Reference `WhatsApp Image 2026-12-12 at 22.22.34 (1).jpeg`; capture `capture job screens` (pro35), 450x800 headless render (not device/DEV).
Round 1: structure matches (order card, red banner, 5 reasons as radio rows, comment, Отправить запрос, Отмена) but radio rows (12 dp padding, 16 sp), banner icon (40 dp) and buttons (54/50 dp) were far larger than the mock - major.
Round 2: rows 8 dp padding / 14 sp / 6 dp gap, banner 34 dp icon, 15/12.5 sp text, buttons 46/42 dp. Closer, but the screen still scrolls: comment, photo strip and buttons sit below the 800 px fold in the capture, whereas the mock fits them. Status stays DESIGN_LOCAL_VERIFIED (not raised).
Kept deviations: order card has no photo thumbnail (no API field) and no category line; the photo strip is shown only for real attachments; status pill is the live status instead of "Активный заказ".

## Round 2 (compare-only, no code change)
Re-captured on current main headless 512x768 and compared against the original reference (`compare-round2.png`: ref | capture | overlay). Remaining deltas, all kept with reason: shared brand header is larger than the mock (shared chrome); no bottom navigation inside pushed screens; illustrations/photos/avatars are icon placeholders or absent (no data / no fake art); chat buttons absent (no messaging in Pro MVP); client full name/phone/rating never reach Pro; real order numbers/addresses differ from the mock text. Status unchanged: DESIGN_LOCAL_VERIFIED where it was, IMPLEMENTED screens stay below verified.

## Round 3 (2026-12-24)
`compare-round3.png`: reference | headless 512x768 capture (not device/DEV). Visual comparison: **PASSED**. This section supersedes the notes above where they differ.
Changed: Denser order card, reason rows and comment: comment, send and cancel now fit the first viewport.
Remaining: No order photo thumbnail and no photo attach strip (the problem report endpoint takes no attachments); no category line; pill shows the live status.
Deviations common to these screens: shared brand header is larger than the mock; pushed screens have no bottom navigation, overflow menu or bell; no district line (not in the job contract); no chat or WhatsApp (no messaging in the Pro MVP).
