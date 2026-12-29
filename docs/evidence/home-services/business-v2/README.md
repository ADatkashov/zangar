# ZANGAR Business, Home Services on Business Design V2

Captures: `apps/zangar_business/test/home_v2_capture_test.dart` (390x844, test fakes). Reference:
`design/home-services/business/v2/`, `domain('home')`. Two compare rounds per screen (second wave: order timeline, analytics, finance, team, catalog, notifications, disputes, profile, onboarding). Screens without the `--light` suffix come from the earlier capture tests.

## Kept deviations

| Reference | Shown | Reason |
|---|---|---|
| «Создать заказ», «Добавить запись», «Добавить перерыв», free slot | absent | no company-side order creation or break API |
| «Клиенты», «Филиалы», «Комиссия 0 ₸», «Проверен», «Ответить» | absent | no API |
| «Аналитика», «Финансы», «Настройки», «Безопасность» as profile rows | analytics from Today and the team menu; finance when the role may handle payments; theme and language are segmented controls inline; security is its own screen (biometric lock, passkeys) | existing screens keep their place; «Активные сессии», «Политика безопасности» have no API |
| Order detail: «#HS-1024» title, domain control, chat button, «Мастер» in the client line | existing titles, phone button, specialist card below; the vertical «Ход работы» timeline is implemented with server event times | no chat on the company side |
| Login and OTP prototype screens | the existing sign-in with Passkey and 6-digit OTP | the prototype is a demo placeholder; identity rules win |
| Reviews «Ответить», per-review client name | average hero, review cards by order | no reply API, no client name in the review |
| Finance «Динамика» bars, month under the hero | hero, operations, commission, awaiting and returned cards, period button, status filters, operation rows | the payments API has totals, not a daily series |
| Analytics «Заказы», «Средний чек»; price on «Популярные услуги» rows | completed, revenue, rating, active specialists; popular rows with the order count | team-stats has no order count or average; popular services are counted from the order list and hidden when it reaches the server cap of 200 |
| Team rows «Дом и ремонт · рейтинг»; no search or filters | specialty, rating, Pro link and availability; search and status filters stay | real data and existing functions |
| Catalog «N мин · price» | «N заказов · от price», row menu, search and filters | the offer has a slot length, not a duration per visit; existing functions stay |
| Support «Обращение», «Новое обращение» | disputes list; help stays an honest note on the profile | there is no support ticket API |
| Notifications rows «Status · #id» | server notification titles, filter chips, «Отметить все как прочитанные» | richer real data |
| Employee, service wizard, onboarding, dispute detail | V2 header, flat V2 buttons and cards; bodies as in the earlier references | the prototype does not draw these states |
| Profile title «Профиль» | «Профиль компании» | the screen is the company hub |
