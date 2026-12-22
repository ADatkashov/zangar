# Screen 15 - Notification center
Reference `WhatsApp Image 2026-12-12 at 22.22.29 (3).jpeg`; capture `capture notifications` (pro15), 450x800 headless render (not device/DEV).
Round 1 (before): major - category chips (Все/Заказы/Расписание/Система) overflowed and were clipped at 450 dp; cards used larger text than the reference.
Round 2 (after): chips 13 sp, compact density, all four visible at 450 dp (still horizontally scrollable on narrow phones/large text); card title 15 sp, body 13.5 sp.
Kept deviations: back arrow instead of the reference's "⋮" menu (pushed route needs Back; the menu has no defined content and the feed is marked read on open); counts and rows are real feed data (fixture differs from the mock); green wave header decoration not drawn.
