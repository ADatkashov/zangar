# ZANGAR Pro, Home Services: Design V2

Reference: `design/home-services/pro/v2/ZANGAR_Pro_Design_V2.html` (`domain('home')`), rendered headless.
Captures: `apps/zangar_pro/test/income_test.dart` (tabs, light and dark) and `test/design_shots_test.dart`,
both on a fake backend with test data. Each `group*.png` row is before | after | V2 reference
(before = the state at the start of the layout pass, after the V2 recolour).

| File | Screens |
|---|---|
| group1-header.png | page header, bell tile, pushed-screen back tile and titles |
| group2-home.png | availability hero, «Сегодня» figures, current work |
| group3-orders.png | order cards, search above the filters, empty state |
| group4-detail.png | order summary and vertical work stepper |
| group5-calendar.png | day strip and entry cards |
| group6-profile.png | identity card and management rows |
| group7-reviews-support.png | rating hero, support requests |
| group8-notifications.png | notification cards |
| group9-settings-security-chat-photos.png | settings, security, support chat, work photos (header and surfaces only) |

## Deviations kept

| Reference | App | Reason |
|---|---|---|
| Price on order and home cards | no price; «Стоимость» on the detail only after an approved estimate | the specialist's order carries no price |
| «Мой доход» | «Оплаты сегодня»: confirmed payments of today's completed orders, a dash if unreadable | client payments, not a payout |
| «Комиссия 0 ₸» | «Выполнено» count | commission is deliberately not read by Pro |
| All income history | latest 40 completed orders, said on screen | one payment request per order; an income endpoint is needed |
| Chat button in the order summary | chat entry below the summary | kept where the existing chat entry is |
| «Заблокировать время», «Свободное время», the «Неделя» chip | «Добавить доступное время», day/week/month switch | no API for blocking time |
| Review list with «Ответить» on the rating page | rating, distribution, link to all reviews | no reply API |
| «Дом и ремонт / Красота» switch on every screen | shown only to an account with both domains | no switch for a single domain |
| Demo state switches, device preview, demo reset, security policy row | absent | prototype-only or no API |
| Filled security rows with icon tiles | existing rows | only surfaces and header changed |
