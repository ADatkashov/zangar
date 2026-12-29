# ZANGAR Pro, Home Services: Design V2

Reference: `design/home-services/pro/v2/ZANGAR_Pro_Design_V2.html` (`domain('home')`), rendered headless.
Captures: `apps/zangar_pro/test/income_test.dart` (390x844, light and dark, fake backend with test data).
The other screens were compared using the existing harness (`test/design_shots_test.dart`, not committed).

## Done

- V2 palette across every Pro screen (indigo accent, cool ground, green only for «online»).
- V2 bottom bar with five tabs: Главная, Заказы, Календарь, Доход, Профиль.
- New «Доход» tab from completed orders and their confirmed direct payments.

## Not done: layout still follows the earlier references

Screen compositions (home header and KPI grid, order list, order detail stepper, calendar day strip, profile card,
reviews, support, notifications, settings, security, chat, photos) were recoloured but not recomposed to V2.
The header keeps the brand row instead of the V2 page title.

## Deviations kept

| Reference | App | Reason |
|---|---|---|
| «Комиссия 0 ₸» | «Выполнено» count | commission is deliberately not read by Pro |
| «Подтверждённый доход» | «Подтверждённые оплаты», with a note | client payments, not a payout; the server has no payout rules |
| All history | latest 40 completed orders, said on screen | one payment request per order; an income endpoint is needed |
| «Заблокировать время», review replies, demo state switches | absent | no API / prototype-only controls |
