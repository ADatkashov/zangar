# ZANGAR Business, Home Services on Business Design V2

Captures: `apps/zangar_business/test/home_v2_capture_test.dart` (390x844, test fakes). Reference:
`design/home-services/business/v2/`, `domain('home')`. Two compare rounds.

## Kept deviations

| Reference | Shown | Reason |
|---|---|---|
| «Создать заказ», «Добавить запись», «Добавить перерыв», free slot | absent | no company-side order creation or break API |
| «Клиенты», «Филиалы», «Комиссия 0 ₸», «Проверен», «Ответить» | absent | no API |
| «Аналитика», «Финансы», «Настройки», «Безопасность» as profile rows | analytics from Today and the team menu; finance when the role may handle payments; theme and language inline | existing screens keep their place |
| Order detail, employee, service and dispute screens | V2 header, colours; previous body composition | not yet recomposed |
| Profile title «Профиль» | «Профиль компании» | the screen is the company hub |
