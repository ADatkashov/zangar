# Screen 35 - Report a problem
Reference `WhatsApp Image 2026-12-12 at 22.22.34 (1).jpeg`; capture `capture job screens` (pro35), 450x800 headless render (not device/DEV).
Round 1: structure matches (order card, red banner, 5 reasons as radio rows, comment, Отправить запрос, Отмена) but radio rows (12 dp padding, 16 sp), banner icon (40 dp) and buttons (54/50 dp) were far larger than the mock - major.
Round 2: rows 8 dp padding / 14 sp / 6 dp gap, banner 34 dp icon, 15/12.5 sp text, buttons 46/42 dp. Closer, but the screen still scrolls: comment, photo strip and buttons sit below the 800 px fold in the capture, whereas the mock fits them. Status stays DESIGN_LOCAL_VERIFIED (not raised).
Kept deviations: order card has no photo thumbnail (no API field) and no category line; the photo strip is shown only for real attachments; status pill is the live status instead of "Активный заказ".
