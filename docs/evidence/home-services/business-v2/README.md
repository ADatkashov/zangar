# ZANGAR Business, Home Services on Business Design V2

Captures: `apps/zangar_business/test/home_v2_capture_test.dart` (390x844, test fakes). Reference:
`design/home-services/business/v2/`, `domain('home')`. Two compare rounds. Screens without the `--light` suffix come from the earlier capture tests.

## Kept deviations

| Reference | Shown | Reason |
|---|---|---|
| «Создать заказ», «Добавить запись», «Добавить перерыв», free slot | absent | no company-side order creation or break API |
| «Клиенты», «Филиалы», «Комиссия 0 ₸», «Проверен», «Ответить» | absent | no API |
| «Аналитика», «Финансы», «Настройки», «Безопасность» as profile rows | analytics from Today and the team menu; finance when the role may handle payments; theme and language inline | existing screens keep their place |
| Order detail: «#HS-1024» title, vertical «Ход работы» timeline, chat button, domain control | V2 header, existing titles, horizontal lifecycle stepper, phone button | titles and stepper carry the existing states (execution, cancelled); no chat on the company side |
| Login and OTP prototype screens | the existing sign-in with Passkey and 6-digit OTP | the prototype is a demo placeholder; identity rules win |
| Reviews «Ответить», per-review client name | average hero, review cards by order | no reply API, no client name in the review |
| Finance «Динамика» bars, «Подтверждённый доход» per month | «Получено» hero for the chosen period, awaiting and returned tiles, history | the payments API has totals, not a daily series |
| Employee, service wizard, service published and dispute screens | V2 header and colours; body as in the earlier references | the prototype does not draw these states |
| Profile title «Профиль» | «Профиль компании» | the screen is the company hub |
