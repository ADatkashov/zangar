# Screen 17 - New assigned orders
Reference `WhatsApp Image 2026-12-12 at 22.22.31.jpeg`; capture `capture orders segments` (pro17), 450x800 headless render (not device/DEV).
Round 1 (before): section title/body, card with tile, title, pill, date/time, address, customer, [Открыть][Подтвердить] already match in structure. Deltas: card text and buttons larger (minor); search/filter row shown (ref 17 has none); no service category line and no row chevron (minor).
Round 2 (after): card title 15, facts 13.5, buttons 40 dp / 14 sp.
Kept deviations: the search + filter row stays on this segment (real, working controls shared with the other segments; the reference variant omits it); category line absent (no category field in the Pro job API); pill reads "Новый заказ" (existing localized status text); the Confirm button opens the order where the confirmation dialog and server state machine live (ref 22).
