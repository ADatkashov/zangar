# Beauty backend: покрытие API тестами

ZANGAR-BEAUTY. Срез `dd2b56af`, `services/beauty/api/openapi.yaml`: 120 операций. Вызываются в API-тестах 115, не вызываются 5.
Метод: статическое сопоставление вызовов MockMvc в `src/test` с операциями, динамические пути проверены вручную. Тесты не запускались. «Есть вызов» не означает, что проверены все ветки и ошибки.

| Группа | Всего | Есть вызов | Нет теста |
|---|---|---|---|
| Каталог, поиск, слоты | 15 | 15 | - |
| Записи: клиент | 8 | 8 | - |
| Записи: салон | 12 | 12 | - |
| Записи: мастер | 6 | 6 | |
| Салон и мастера (настройка) | 31 | 30 | `GET /partner/specialists/{specialistId}/time-off` |
| Оплата и отчёты | 7 | 7 | - |
| Отзывы и контакты | 6 | 6 | - |
| Уведомления и realtime | 13 | 10 | `POST /pro/notifications/read`, `GET /notifications/preferences`, `GET /pro/realtime/events` |
| Control | 22 | 22 | - |

## Операции по группам

Пути без префикса `/api/v1`.

| Группа | Операции | Основные тесты |
|---|---|---|
| Каталог, поиск, слоты | `GET /catalog/categories`<br>`GET /catalog/services`<br>`GET /catalog/services/{id}`<br>`GET /catalog/services/{id}/slots`<br>`GET /public/categories`<br>`GET /public/salons`<br>`GET /public/salons/{id}`<br>`GET /public/salons/{id}/reviews`<br>`GET /consumer/favorites/salons`<br>`PUT /consumer/favorites/salons/{id}`<br>`DELETE /consumer/favorites/salons/{id}`<br>`GET /public/status`<br>`GET /public/salons/{id}/slots`<br>`GET /public/salons/{id}/next-slot`<br>`GET /public/salons/{id}/specialists` | CatalogApiTest, PublicSalonApiTest, PublicBookingApiTest, CapacityApiTest, SpecialistScheduleApiTest, DirectionGateApiTest |
| Записи: клиент | `GET /consumer/appointments`<br>`POST /consumer/appointments`<br>`GET /consumer/appointments/{id}`<br>`POST /consumer/appointments/{id}/cancel`<br>`POST /consumer/appointments/{id}/reschedule`<br>`POST /consumer/appointments/{id}/confirm-completion`<br>`GET /consumer/appointments/{id}/cancellation-policy`<br>`GET /consumer/appointments/{id}/reschedule-slots` | AppointmentApiTest, BookingConcurrencyApiTest, BookingRulesApiTest, MultiServiceApiTest, VersionAndConflictApiTest, CrossRoleLifecycleApiTest |
| Записи: салон | `POST /partner/appointments`<br>`GET /partner/appointments`<br>`GET /partner/appointments/{id}`<br>`POST /partner/appointments/{id}/confirm`<br>`POST /partner/appointments/{id}/decline`<br>`POST /partner/appointments/{id}/assign`<br>`POST /partner/appointments/{id}/cancel`<br>`POST /partner/appointments/{id}/start`<br>`POST /partner/appointments/{id}/complete`<br>`POST /partner/appointments/{id}/no-show`<br>`POST /partner/appointments/{id}/reschedule`<br>`GET /partner/appointments/{id}/reschedule-slots` | AppointmentApiTest, WalkInApiTest, AppointmentListApiTest, BookingConcurrencyApiTest, ShardRoutingApiTest |
| Записи: мастер | `GET /pro/appointments`<br>`GET /pro/appointments/{id}`<br>`POST /pro/appointments/{id}/accept`<br>`POST /pro/appointments/{id}/decline`<br>`POST /pro/appointments/{id}/start`<br>`POST /pro/appointments/{id}/complete` | AppointmentApiTest, BookingRulesApiTest, ReviewApiTest, BookingConcurrencyApiTest, CrossRoleLifecycleApiTest |
| Салон и мастера (настройка) | `GET /partner/me`<br>`PUT /partner/me`<br>`GET /partner/services`<br>`POST /partner/services`<br>`PUT /partner/services/{id}`<br>`GET /partner/specialists`<br>`POST /partner/specialists`<br>`PUT /partner/specialists/{id}`<br>`PUT /partner/specialists/{id}/availability`<br>`POST /partner/specialists/{id}/invite`<br>`DELETE /partner/specialists/{id}/invite`<br>`DELETE /partner/specialists/{id}/account`<br>`POST /pro/invite/accept`<br>`GET /partner/schedule`<br>`PUT /partner/schedule`<br>`GET /pro/me`<br>`PUT /pro/availability`<br>`GET /partner/specialists/{specialistId}/time-off`<br>`POST /partner/specialists/{specialistId}/time-off`<br>`DELETE /partner/specialists/{specialistId}/time-off/{timeOffId}`<br>`GET /partner/services/{id}/gallery`<br>`POST /partner/services/{id}/gallery`<br>`POST /partner/services/{id}/gallery/confirm`<br>`DELETE /partner/services/{id}/gallery/{imageId}`<br>`POST /partner/specialists/{id}/photo`<br>`POST /partner/specialists/{id}/photo/confirm`<br>`POST /partner/logo`<br>`POST /partner/logo/confirm`<br>`GET /partner/specialists/{id}/schedule`<br>`PUT /partner/specialists/{id}/schedule`<br>`GET /pro/schedule` | CatalogApiTest, SalonEditApiTest, SpecialistInviteApiTest, ProRoleGrantApiTest, TimeOffConflictApiTest, SpecialistScheduleApiTest, MediaApiTest |
| Оплата и отчёты | `GET /consumer/appointments/{id}/payment`<br>`PUT /consumer/appointments/{id}/payment`<br>`POST /consumer/appointments/{id}/payment/claim`<br>`GET /partner/appointments/{id}/payment`<br>`POST /partner/appointments/{id}/payment/confirm`<br>`POST /partner/appointments/{id}/payment/reject`<br>`GET /partner/reports/finance` | PaymentApiTest, BookingConcurrencyApiTest, ReportAndRealtimeApiTest, WalkInApiTest |
| Отзывы и контакты | `GET /consumer/appointments/{id}/review`<br>`POST /consumer/appointments/{id}/review`<br>`GET /partner/appointments/{id}/review`<br>`GET /partner/reviews`<br>`GET /pro/reviews`<br>`DELETE /consumer/client-contact` | ReviewApiTest, PublicSalonApiTest, ClientContactApiTest, CrossRoleLifecycleApiTest |
| Уведомления и realtime | `GET /me/notifications`<br>`POST /me/notifications/read`<br>`GET /partner/notifications`<br>`POST /partner/notifications/read`<br>`GET /pro/notifications`<br>`POST /pro/notifications/read`<br>`PUT /notifications/devices`<br>`DELETE /notifications/devices`<br>`GET /notifications/preferences`<br>`PUT /notifications/preferences`<br>`GET /consumer/realtime/events`<br>`GET /partner/realtime/events`<br>`GET /pro/realtime/events` | NotificationApiTest, PushApiTest, ReportAndRealtimeApiTest, ShardRoutingApiTest |
| Control | `GET /control/partners`<br>`POST /control/partners`<br>`GET /control/appointments`<br>`GET /control/appointments/{id}`<br>`GET /control/reviews`<br>`PUT /control/reviews/{id}/publication`<br>`GET /control/me`<br>`GET /control/admins`<br>`POST /control/admins`<br>`PUT /control/admins/{subject}/role`<br>`POST /control/admins/{subject}/deactivate`<br>`POST /control/admins/{subject}/activate`<br>`GET /control/audit-log`<br>`GET /control/partners/{id}`<br>`GET /control/summary`<br>`POST /control/partners/{id}/suspend`<br>`POST /control/partners/{id}/restore`<br>`POST /control/specialists/{id}/suspend`<br>`POST /control/specialists/{id}/restore`<br>`POST /control/services/{id}/suspend`<br>`POST /control/services/{id}/restore`<br>`GET /control/analytics` | ControlOperatorApiTest, ControlModerationApiTest, ReviewApiTest, ShardRoutingApiTest |

## Слабое покрытие

| Операция / область | Что есть | Чего не хватает |
|---|---|---|
| `POST /partner/appointments/{id}/cancel` | версия, чужой салон, недопустимый статус, тест флага | гонки с `start`, освобождение слота |
| `POST /partner/appointments/{id}/reschedule` | только ShardRoutingApiTest | смена мастера, статусы, конфликты (B7) |
| `POST /partner/appointments/{id}/assign` | успех и уведомления | переназначение, занятый мастер, чужой мастер - проверить отдельно |
| Control: права операторов по ролям на чтение каталога и записей | ControlOperatorApiTest | таблица «роль - операция» для всех `/control/**` |
| Контракт | ContractDriftTest, ContractSchemaTest, EndpointAuthorizationGuardTest | - |
