# ZANGAR Client: Beauty visual references

Static references that follow `design/home-services/client/v2/` (the V2 prototype, its palette, icons and bottom
navigation; the follow-up HTML files for confirmation, orders and review). Russian only. All names, numbers and
addresses are fictional. No photos: a drawn interior stands where the app shows the salon's own images.

## Files

- `png/<id>-light|dark.png`: 390x844 at scale 2 (first viewport; content below the fold scrolls).
- Source: `index.html?screen=<id>&theme=light|dark`, `screens.js`, `client.css`, `tokens.css`. Fonts are loaded
  from `packages/zangar_design/fonts`. Re-render: `node render.js`.

## Screens (42, 84 PNG)

Paths are under `/api/v1` of the Beauty service.

| id | Screen | State | Backend |
|---|---|---|---|
| `home` | Главная с ближайшей записью | Главная: направления, ближайшая запись | GET /consumer/appointments, /public/salons (есть) |
| `hub` | Сервисы | Сервисы | GET /public/categories (есть) |
| `catalog` | Каталог красоты | Каталог | GET /public/salons, /public/categories |
| `search` | Результаты поиска | Поиск | GET /public/salons?query&availableToday |
| `filters` | Фильтры (шторка) | Фильтры | categoryId, sort, availableToday, lat/lon |
| `city` | Выбор города (шторка) | Город | city; список городов клиента - нет эндпоинта |
| `salon-services` | Салон: услуги (ничего не выбрано) | Услуги, ничего не выбрано | GET /public/salons/{id} |
| `salon-selected` | Салон: выбраны услуги, сумма и длительность | Выбор услуг, итог цены и длительности | то же; сумму повторно считает сервер |
| `salon-masters` | Салон: мастера | Вкладка Мастера | specialists в карточке салона |
| `salon-reviews` | Салон: отзывы | Вкладка Отзывы | GET /public/salons/{id}/reviews |
| `salon-about` | Салон: о салоне | Вкладка О салоне | workingHours, addressText |
| `booking-specialist` | Выбор мастера | Выбор мастера | specialists в карточке салона |
| `booking-slots` | Дата и время | Дата и слоты | GET /catalog/services/{id}/slots (только после входа) |
| `slots-empty` | Нет свободного времени | Нет свободного времени | то же |
| `booking-confirm` | Подтверждение записи | Подтверждение | POST /consumer/appointments + Idempotency-Key |
| `booking-repeat` | Повтор записи | Повтор записи | items прошлой записи + POST |
| `booking-slot-taken` | Слот заняли (409) | 409 slot_taken | то же |
| `booking-created` | Запись создана | Запись создана (pending) | GET /consumer/appointments/{id} |
| `booking-detail` | Детали записи (подтверждена) | Подтверждённая запись | GET /consumer/appointments/{id} |
| `orders-active` | Заказы: активные записи | История: активные | GET /consumer/appointments |
| `orders-history` | Заказы: история | История: завершённые, отменённые, неявка | GET /consumer/appointments |
| `reschedule` | Перенос записи | Перенос | POST /consumer/appointments/{id}/reschedule |
| `cancel` | Отмена записи (шторка) | Отмена | POST /consumer/appointments/{id}/cancel |
| `booking-cancelled` | Запись отменена | Отменённая запись | consumerCancelReason |
| `notifications` | Напоминания и уведомления | Уведомления и напоминание | GET /me/notifications; напоминания по времени - нет |
| `notification-settings` | Настройки уведомлений | Настройки push | GET/PUT /notifications/preferences |
| `chat` | Чат с салоном | Чат | нет эндпоинтов |
| `payment-method` | Оплата: выбор способа | Выбор способа прямой оплаты | PUT /consumer/appointments/{id}/payment, POST .../claim |
| `payment-processing` | Оплата: ждёт подтверждения салона | Ждёт подтверждения | GET /consumer/appointments/{id}/payment |
| `payment-confirmed` | Оплата подтверждена | Подтверждена | то же |
| `payment-disputed` | Оплата оспорена | Спор | то же; поддержка - нет эндпоинта |
| `review` | Отзыв о визите | Отзыв | POST /consumer/appointments/{id}/review |
| `review-sent` | Отзыв отправлен на модерацию | Отзыв на модерации | published=false |
| `favorites` | Избранные салоны | Избранное | GET/PUT/DELETE /consumer/favorites/salons |
| `favorites-empty` | Избранное: пусто | Избранное пусто | то же |
| `guest-gate` | Гость: вход перед записью | Вход перед записью | клиентская логика |
| `login-phone` | Вход: номер телефона | Телефон | Keycloak, не Beauty API |
| `login-otp` | Вход: код из SMS (6 цифр) | Код из 6 цифр | Keycloak, не Beauty API |
| `state-loading` | Загрузка каталога | Загрузка | - |
| `state-empty` | Каталог: ничего не найдено | Пусто | - |
| `state-error` | Ошибка загрузки | Ошибка | - |
| `state-offline` | Нет сети | Нет сети | - |

## Deviations from the V2 prototype

Removed because the backend has no data or the V2 README forbids demo features: photographs, distances and district
names, free-slot chips on salon cards, verified mark, master ratings, "Дома" filter, phone call button, comment field
on booking, review photos, drawn map and ETA, demo stage buttons, online presence in chat. The OTP has 6 digits.
Payment method is chosen after the visit (the API accepts it for an existing appointment), not at confirmation.
Salon "Открыто до" is derived from `workingHours` and the salon time zone. Distance may be shown only when the
client sends `lat`/`lon` (`distanceMeters`).

## Missing backend

1. Chat between client and salon (the `chat` screen and both "Чат"/"Написать" buttons; hide them until it exists).
2. Public (guest) slots: slots need a token today, so a guest cannot see times before sign-in.
3. Scheduled visit reminders (the feed is derived from appointment events only).
4. Next free slots in the salon list (V2 shows them; omitted here).
5. City list for the city picker.
6. Support request for a disputed payment.
7. Salon payment requisites (transfer details, QR).
8. Salon description and phone; specialist rating and service-to-specialist relation; comment to a booking.
9. Response schemas in the Beauty OpenAPI.

Appointment lists have no pagination.
