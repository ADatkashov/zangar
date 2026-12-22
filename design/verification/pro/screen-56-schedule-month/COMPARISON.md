# Screen 56 - Orders calendar (month)
Round 1 audit (no code change; capture 'capture schedule' pro56, 400x800 headless, light/dark/320 variants exist). Structure matches: mode switch, month grid with order dots and selected day, legend, selected-day orders list. Deviations: nav order is Главная/Заказы/Расписание/Профиль (reference Главная/Расписание/Заказы/Профиль, kept: app-wide shell order); reference green brand bar vs app brand header; legend 'Недоступен' has no API data; reference title 'Календарь заказов' absent. Status stays AUDITED (no second round).

## Round 2 (code change; compare-round2.png, after.png, after_320.png)
Fixed: title «Календарь заказов» (reference) shown for the month view; selected-day heading «Заказы на 22 декабря» + «3 заказа» with plural (was «Заказы на выбранный день: 22 декабря» + bare «3»); order rows restyled to the reference: time column («09:00 – / 10:30»), tool tile, number, service, address, status pill top right.
Remaining: legend counts follow data («Запланированы (3)»); 'Недоступен' legend has no API data (kept, honest); nav order and brand bar deviations unchanged; month grid has more row spacing than the reference (reference cells ~42 px vs ~65 px) - minor; service icons generic.
Checks: flutter analyze clean, flutter test all green.
