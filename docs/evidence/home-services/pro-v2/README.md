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
| group9-settings-security-chat-photos.png | settings, security, support chat, work photos (first round) |

## Second compare round

`round2-*.png`: top row light, bottom row dark, V2 reference in the last column (the prototype renders in light only).
Dark captures are made with `ZANGAR_DARK=1`.

| File | Screens | Found and fixed |
|---|---|---|
| round2-detail.png | new order, on the way, in progress, completed with payment | new order repeated «Открыть на карте» (placeholder map strip removed) |
| round2-calendar-profile.png | calendar day, profile | mode switch was grey with a filled pill; now the V2 soft track with a card segment |
| round2-reviews-support.png | reviews, review, dispute, help, requests | reviews had no rating hero; empty requests had two «Создать обращение» buttons |
| round2-notifications-settings-security.png | notifications, settings, security, passkeys | security and «Навигатор» rows had no icon tiles |
| round2-chat-photos.png | support chats, work photos | own messages now solid violet, the other side soft violet, square send tile |

Also in this round: the beige placeholder tone (chips, rating bars, the «Отмена» button) is now soft violet.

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
| «Отметить прочитанными» button | absent | opening the screen already marks everything read |
| Inline RU/KK/EN buttons in settings | language and theme rows opening a sheet | same function, existing control |
| «Политика безопасности» row, «Активные сессии» list | passkeys and this device only | no document or session-list API |
| Client name and avatar on review cards, «Ответить» | order and service only | not in the review contract; no reply API |
