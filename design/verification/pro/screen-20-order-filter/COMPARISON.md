# Screen 20 - Order filtering
Reference `WhatsApp Image 2026-12-12 at 22.22.30 (1).jpeg`; capture `capture filter and client 20 34` (pro20), 450x800 headless render, light theme only (not device/DEV).
Round 1 (before): sections (Статус, Период, Сортировка), Применить and Сбросить present, but chips (16/12 padding, 15 sp), cards and buttons were much larger than the mock, so Сбросить fell below the fold - major/minor.
Round 2 (after): chips 12/7 padding, 13.5 sp; list rows 8 dp; buttons 48/44 dp; both buttons visible without scrolling at 450x800.
Kept deviations (no data in the Pro API, no dead controls): "Тип услуги" checkboxes (no service category field), "Свой период" chip (no custom range contract), "Сначала по расстоянию" sort (no distance/coordinates in the list contract); the search field stays (real, shared with the list); status default is "Все"/"Весь период" instead of the mock's preselected Новые/Сегодня.
