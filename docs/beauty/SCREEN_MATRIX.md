# Beauty: матрица экранов (проверено по коду, main 7ebecaf)

## Правила статусов

- READY - экран реализован в приложении на реальном API Beauty и покрыт тестами. Отсутствующие в API декоративные поля указаны в примечании. **Визуальное соответствие референсу не подтверждено ни для одного экрана.** В `docs/evidence/beauty/business/` есть только тестовые захваты на фейковом бэкенде; сравнения с референсом, проверки на устройстве и входа на DEV нет.
- REUSABLE - кода Beauty нет, но общий компонент или экран HS можно использовать по сути без переделки.
- NEEDS_EXTENSION - есть частичная реализация Beauty или существующий экран/компонент, который надо доработать.
- NOT_IMPLEMENTED - кода нет, ядро API есть, переиспользуется немного.
- BLOCKED - ядро функции не имеет API (или мешает Identity); построить честно нельзя.

Столбец "OpenAPI" относится к `services/beauty/api/openapi.yaml` (0.8.0). Пути в столбце API даны относительно `/api/v1`. Ссылки D1-D4 расшифрованы в конце. README в `design/beauty/*` местами устарели: в 0.8.0 уже есть `PUT /partner/me`, invite/account, `PUT /partner/specialists/{id}`, control admins, audit-log, summary, partners/{id}, suspend/restore.

Строки соответствуют экранам из README референсов; указан светлый default-вариант (есть также dark и состояния; у Control - ещё phone). Пути кода без префикса `packages/` для `zangar_design`, `zangar_push` и т.п. относятся к `packages/<name>/lib/`.

## Итоги

| Приложение | READY | REUSABLE | NEEDS_EXTENSION | NOT_IMPLEMENTED | BLOCKED | Всего |
|---|---|---|---|---|---|---|
| Client | 0 | 9 | 14 | 18 | 1 | 42 |
| Business | 11 | 1 | 10 | 1 | 18 | 41 |
| Pro | 0 | 1 | 5 | 7 | 14 | 27 |
| Control | 0 | 5 | 8 | 7 | 13 | 33 |

## Client

| Референс | Существующий код | Требуемый API | OpenAPI | Статус | Примечание |
|---|---|---|---|---|---|
| `design/beauty/client/png/home-light.png` | apps/zangar_client/lib/shell/super_home.dart, apps/zangar_client/lib/verticals/vertical_cards.dart | GET /consumer/appointments, /public/salons; verticals (HS) | да | NEEDS_EXTENSION | Карточка Beauty отфильтрована: openable={home_services}; блоков записи и салонов нет |
| `design/beauty/client/png/hub-light.png` | apps/zangar_client/lib/verticals/services_hub.dart | GET /public/categories; GET /verticals (HS) | да | NEEDS_EXTENSION | home_shell.dart:108 открывает только home_services; в HS V85 beauty выключен |
| `design/beauty/client/png/catalog-light.png` | нет | GET /public/salons, /public/categories | да | NOT_IMPLEMENTED | HS catalog_tab привязан к моделям HS |
| `design/beauty/client/png/search-light.png` | нет | GET /public/salons?query&availableToday | да | NOT_IMPLEMENTED | Паттерн search/search_screen.dart |
| `design/beauty/client/png/filters-light.png` | нет | categoryId, sort, availableToday, lat/lon | да | NOT_IMPLEMENTED |  |
| `design/beauty/client/png/city-light.png` | apps/zangar_client/lib/shell/city_picker_screen.dart, shell/city_api.dart | city в /public/salons; список городов из HS /api/v1/cities | частично (списка нет в Beauty) | REUSABLE | Городской справочник общий, берётся из HS |
| `design/beauty/client/png/salon-services-light.png` | нет | GET /public/salons/{id} | да | NOT_IMPLEMENTED | zangar_design/src/service/* частично пригодны |
| `design/beauty/client/png/salon-selected-light.png` | нет | то же; сумму считает сервер | да | NOT_IMPLEMENTED | zangar_design order_bar.dart пригоден |
| `design/beauty/client/png/salon-masters-light.png` | нет | specialists в SalonDetail | да | NOT_IMPLEMENTED | master_card.dart пригоден; рейтинга мастера в API нет |
| `design/beauty/client/png/salon-reviews-light.png` | нет | GET /public/salons/{id}/reviews | да | NOT_IMPLEMENTED |  |
| `design/beauty/client/png/salon-about-light.png` | нет | workingHours, addressText | частично (нет описания и телефона) | NOT_IMPLEMENTED |  |
| `design/beauty/client/png/booking-specialist-light.png` | нет | specialists в SalonDetail | да | NOT_IMPLEMENTED | Связи услуга-мастер нет |
| `design/beauty/client/png/booking-slots-light.png` | нет | GET /catalog/services/{id}/slots | да (только с токеном) | NOT_IMPLEMENTED | Гость слотов не видит |
| `design/beauty/client/png/slots-empty-light.png` | нет | то же | да | NOT_IMPLEMENTED |  |
| `design/beauty/client/png/booking-confirm-light.png` | нет | POST /consumer/appointments + Idempotency-Key | да | NOT_IMPLEMENTED | zangar_design/src/checkout/* пригодны |
| `design/beauty/client/png/booking-repeat-light.png` | нет | items прошлой записи + POST | да | NOT_IMPLEMENTED |  |
| `design/beauty/client/png/booking-slot-taken-light.png` | нет | 409 slot_taken | да | NOT_IMPLEMENTED |  |
| `design/beauty/client/png/booking-created-light.png` | zangar_design/src/checkout/order_result.dart, success_badge.dart, next_steps.dart | GET /consumer/appointments/{id} | да | REUSABLE | Общие компоненты результата |
| `design/beauty/client/png/booking-detail-light.png` | нет | GET /consumer/appointments/{id} | да | NOT_IMPLEMENTED | Переиспользуются zangar_calendar (кнопка "в календарь") и zangar_maps_launcher |
| `design/beauty/client/png/orders-active-light.png` | apps/zangar_client/lib/orders/orders_screen.dart | GET /consumer/appointments | да (без пагинации, максимум 200) | NEEDS_EXTENSION | Нужен фильтр по направлению и второй источник данных |
| `design/beauty/client/png/orders-history-light.png` | apps/zangar_client/lib/orders/order_history_screen.dart | GET /consumer/appointments | да | NEEDS_EXTENSION | то же |
| `design/beauty/client/png/reschedule-light.png` | нет | POST /consumer/appointments/{id}/reschedule; слоты | частично | NOT_IMPLEMENTED | Слоты не исключают переносимую запись (дефект бэкенда D2) |
| `design/beauty/client/png/cancel-light.png` | нет | POST /consumer/appointments/{id}/cancel | да | NOT_IMPLEMENTED | Лист отмены в orders/order_sheets.dart привязан к HS |
| `design/beauty/client/png/booking-cancelled-light.png` | нет | consumerCancelReason | да | NOT_IMPLEMENTED |  |
| `design/beauty/client/png/notifications-light.png` | apps/zangar_client/lib/shell/notification_center.dart, notifications_screen.dart; zangar_design notifications_view.dart | GET /me/notifications, POST /me/notifications/read | да (напоминаний по времени нет) | NEEDS_EXTENSION | Нужна вторая лента |
| `design/beauty/client/png/notification-settings-light.png` | apps/zangar_client/lib/account/notification_settings_screen.dart; zangar_push settings_screen.dart | GET/PUT /notifications/preferences; PUT /notifications/devices | да | NEEDS_EXTENSION | PushService регистрирует устройство только в HS |
| `design/beauty/client/png/chat-light.png` | нет (пакет zangar_chat) | чат | нет | BLOCKED | UI пакета пригоден, ChatApi нужен для Beauty |
| `design/beauty/client/png/payment-method-light.png` | apps/zangar_client/lib/payments/direct_payment_screen.dart | PUT /consumer/appointments/{id}/payment, POST .../claim | да | NEEDS_EXTENSION | Отвязать экран от моделей HS |
| `design/beauty/client/png/payment-processing-light.png` | apps/zangar_client/lib/payments/direct_payment_status.dart | GET /consumer/appointments/{id}/payment | да | NEEDS_EXTENSION |  |
| `design/beauty/client/png/payment-confirmed-light.png` | apps/zangar_client/lib/payments/direct_payment_status.dart | то же | да | NEEDS_EXTENSION |  |
| `design/beauty/client/png/payment-disputed-light.png` | apps/zangar_client/lib/payments/direct_payment_status.dart | то же; обращение в поддержку | частично | NEEDS_EXTENSION | Поддержки для Beauty в API нет |
| `design/beauty/client/png/review-light.png` | apps/zangar_client/lib/orders/review_screen.dart | POST /consumer/appointments/{id}/review | да | NEEDS_EXTENSION | Контроллер привязан к HS |
| `design/beauty/client/png/review-sent-light.png` | apps/zangar_client/lib/orders/review_screen.dart | published=false | да | NEEDS_EXTENSION |  |
| `design/beauty/client/png/favorites-light.png` | apps/zangar_client/lib/favorites/favorites_screen.dart | GET/PUT/DELETE /consumer/favorites/salons | да | NEEDS_EXTENSION | Добавить вкладку салонов |
| `design/beauty/client/png/favorites-empty-light.png` | apps/zangar_client/lib/favorites/favorites_screen.dart | то же | да | NEEDS_EXTENSION |  |
| `design/beauty/client/png/guest-gate-light.png` | apps/zangar_client/lib/ui/route_guard.dart, guest mode в app.dart | клиентская логика | не нужен | REUSABLE |  |
| `design/beauty/client/png/login-phone-light.png` | apps/zangar_client/lib/ui/sign_in_screen.dart, zangar_phone_signin | Keycloak | не нужен | REUSABLE | Общий вход уже работает |
| `design/beauty/client/png/login-otp-light.png` | apps/zangar_client/lib/ui/sign_in_screen.dart, zangar_phone_signin | Keycloak (6 цифр) | не нужен | REUSABLE |  |
| `design/beauty/client/png/state-loading-light.png` | zangar_design states.dart, apps/zangar_client/lib/ui/async_view.dart | - | не нужен | REUSABLE |  |
| `design/beauty/client/png/state-empty-light.png` | zangar_design states.dart | - | не нужен | REUSABLE |  |
| `design/beauty/client/png/state-error-light.png` | zangar_design states.dart | - | не нужен | REUSABLE |  |
| `design/beauty/client/png/state-offline-light.png` | zangar_design states.dart | - | не нужен | REUSABLE |  |

## Business

| Референс | Существующий код | Требуемый API | OpenAPI | Статус | Примечание |
|---|---|---|---|---|---|
| `design/beauty/business/png/01-dashboard--default--light.png` | apps/zangar_business/lib/beauty/home_tab.dart | GET /partner/me, /partner/appointments, /partner/notifications; аналитика | частично (аналитики нет) | NEEDS_EXTENSION | Нет загрузки, выручки, колокольчика, быстрых действий "Запись"/"Клиенты"; лимит 200 (D1) |
| `design/beauty/business/png/02-calendar-day--default--light.png` | apps/zangar_business/lib/beauty/bookings_tab.dart (список, не сетка) | /partner/appointments?from&to&specialistId; график мастера | нет | BLOCKED | Диапазона дат и графика мастера в API нет |
| `design/beauty/business/png/03-calendar-week--default--light.png` | нет | /partner/appointments?from&to | нет | BLOCKED |  |
| `design/beauty/business/png/04-calendar-month--default--light.png` | нет | /partner/appointments?from&to | нет | BLOCKED |  |
| `design/beauty/business/png/05-calendar-filters--default--light.png` | apps/zangar_business/lib/beauty/bookings_tab.dart (чипы статуса) | status; specialistId, период | частично | NEEDS_EXTENSION | Только статус |
| `design/beauty/business/png/06-appointment-pending--default--light.png` | apps/zangar_business/lib/beauty/booking_screen.dart, booking_actions.dart | GET /partner/appointments/{id}, confirm, decline | да | READY | Имени и контакта клиента нет (решение по приватности) |
| `design/beauty/business/png/07-appointment-assigned--default--light.png` | apps/zangar_business/lib/beauty/booking_screen.dart, booking_actions.dart | start, reschedule, assign, no-show, cancel | да | READY | Истории событий в partner API нет |
| `design/beauty/business/png/08-appointment-payment--default--light.png` | apps/zangar_business/lib/beauty/booking_payment.dart | GET payment, confirm, reject | да | READY | Итоговая цена выше "от" не поддержана |
| `design/beauty/business/png/09-assign-specialist--default--light.png` | apps/zangar_business/lib/beauty/master_sheet.dart | GET /partner/specialists, POST assign | да | READY | Доступность мастера вычисляется через слоты |
| `design/beauty/business/png/10-cancel-confirm--default--light.png` | apps/zangar_business/lib/beauty/booking_actions.dart (beautyConfirm) | POST cancel | да | READY |  |
| `design/beauty/business/png/11-create-services--default--light.png` | нет | POST /partner/appointments | нет | BLOCKED | Записи администратором нет |
| `design/beauty/business/png/12-create-time--default--light.png` | нет | POST /partner/appointments; клиент без аккаунта | нет | BLOCKED |  |
| `design/beauty/business/png/13-reschedule--default--light.png` | apps/zangar_business/lib/beauty/reschedule_screen.dart | слоты; POST reschedule | частично | NEEDS_EXTENSION | Текущая запись занимает свои же слоты (D2) |
| `design/beauty/business/png/14-block-time--default--light.png` | apps/zangar_business/lib/beauty/time_off_sheet.dart | POST /partner/specialists/{id}/time-off | да | NEEDS_EXTENSION | Оформлено как отсутствие; отдельного экрана блокировки нет |
| `design/beauty/business/png/15-breaks--default--light.png` | нет | GET/PUT график мастера | нет | BLOCKED |  |
| `design/beauty/business/png/16-time-off--default--light.png` | apps/zangar_business/lib/beauty/time_off_screen.dart, time_off_sheet.dart | GET/POST/DELETE time-off | да | READY | 409 has_active_bookings обрабатывается |
| `design/beauty/business/png/17-services--default--light.png` | apps/zangar_business/lib/beauty/services_screen.dart | GET/POST /partner/services | да | READY |  |
| `design/beauty/business/png/18-service-editor--default--light.png` | apps/zangar_business/lib/beauty/service_editor.dart, service_form.dart | PUT /partner/services/{id}, /catalog/categories | частично (нет GET услуги, add-ons, мастеров) | NEEDS_EXTENSION | Тексты скрытой услуги прочитать нельзя |
| `design/beauty/business/png/19-service-photos--default--light.png` | нет | GET/POST/confirm/DELETE .../gallery | да | NOT_IMPLEMENTED | Образец ui/service_photos.dart (привязан к HS ServicesApi) |
| `design/beauty/business/png/20-addons--default--light.png` | нет | add-ons CRUD | нет | BLOCKED |  |
| `design/beauty/business/png/21-service-specialists--default--light.png` | нет | связь услуга-мастер | нет | BLOCKED |  |
| `design/beauty/business/png/22-specialists--default--light.png` | apps/zangar_business/lib/beauty/team_tab.dart | GET /partner/specialists | да | READY | Специализации и рейтинга в API нет |
| `design/beauty/business/png/23-invite--default--light.png` | apps/zangar_business/lib/beauty/specialist_screen.dart, invite_card.dart | POST specialists, POST/DELETE invite | да (без специализации и услуг) | NEEDS_EXTENSION | Добавление по имени + код; принять код в Pro сейчас нельзя (D3) |
| `design/beauty/business/png/24-specialist-profile--default--light.png` | apps/zangar_business/lib/beauty/specialist_screen.dart | availability, PUT specialist, photo, reviews | частично | NEEDS_EXTENSION | Нет фото, отзывов, загрузки |
| `design/beauty/business/png/25-specialist-schedule--default--light.png` | нет | график мастера | нет (есть только график салона) | BLOCKED |  |
| `design/beauty/business/png/26-more--default--light.png` | apps/zangar_business/lib/beauty/more_tab.dart | GET /partner/me | да | NEEDS_EXTENSION | Нет безопасности, уведомлений (D4) |
| `design/beauty/business/png/27-salon-profile--default--light.png` | apps/zangar_business/lib/beauty/salon_screen.dart, salon_form.dart | GET/PUT /partner/me, /partner/logo | да (нет описания и телефона) | NEEDS_EXTENSION | Загрузки логотипа нет |
| `design/beauty/business/png/28-branches--default--light.png` | нет | branches CRUD | нет | BLOCKED |  |
| `design/beauty/business/png/29-hours--default--light.png` | apps/zangar_business/lib/beauty/hours_screen.dart, hours_form.dart | GET/PUT /partner/schedule | да | READY | Праздничных дат в API нет |
| `design/beauty/business/png/30-rooms--default--light.png` | нет | кабинеты и оборудование | нет | BLOCKED |  |
| `design/beauty/business/png/31-booking-rules--default--light.png` | нет | правила записи и отмены | нет | BLOCKED |  |
| `design/beauty/business/png/32-clients--default--light.png` | нет | GET /partner/clients | нет | BLOCKED |  |
| `design/beauty/business/png/33-client-card--default--light.png` | нет | GET /partner/clients/{id}, заметки, чат | нет | BLOCKED |  |
| `design/beauty/business/png/34-finance--default--light.png` | apps/zangar_business/lib/beauty/finance_tab.dart | appointments + payment; finance summary | частично | NEEDS_EXTENSION | Нет итогов и периодов; считается по максимум 200 записям (D1) |
| `design/beauty/business/png/35-analytics--default--light.png` | нет | /partner/analytics/* | нет | BLOCKED |  |
| `design/beauty/business/png/36-period--default--light.png` | нет | finance summary?from&to | нет | BLOCKED |  |
| `design/beauty/business/png/37-reviews--default--light.png` | apps/zangar_business/lib/beauty/reviews_screen.dart | GET /partner/reviews?published | да | READY | Сводного рейтинга нет |
| `design/beauty/business/png/38-notifications--default--light.png` | нет; apps/zangar_business/lib/ui/notifications_screen.dart, zangar_design notifications_view.dart | GET /partner/notifications, read, devices, preferences | да | REUSABLE | HS-экран привязан к OrdersApi; берётся общий view (D4) |
| `design/beauty/business/png/39-chats--default--light.png` | нет | чат | нет | BLOCKED |  |
| `design/beauty/business/png/40-chat--default--light.png` | нет | чат | нет | BLOCKED |  |
| `design/beauty/business/png/41-workspace--default--light.png` | packages/zangar_workspaces, apps/zangar_business/lib/shell/workspace_switch_button.dart | GET /partner/me (Beauty), /partner/access (HS) | да | READY | Покрыто тестами пакета и приложения |

## Pro

| Референс | Существующий код | Требуемый API | OpenAPI | Статус | Примечание |
|---|---|---|---|---|---|
| `design/beauty/pro/png/01-today--default--light.png` | нет; образец apps/zangar_pro/lib/ui/dashboard_screen.dart | GET /pro/me, /pro/appointments, PUT /pro/availability, accept | да (кабинета/ресурса нет) | NOT_IMPLEMENTED | HS dashboard привязан к JobsApi |
| `design/beauty/pro/png/02-calendar-day--default--light.png` | apps/zangar_pro/lib/ui/schedule_day_view.dart, schedule_time_rail.dart | GET /pro/appointments; диапазон, перерывы | частично | NEEDS_EXTENSION | Отвязать от моделей HS; лимит 200 (D1) |
| `design/beauty/pro/png/03-calendar-week--default--light.png` | apps/zangar_pro/lib/ui/schedule_week_strip.dart | GET /pro/appointments | частично | NEEDS_EXTENSION |  |
| `design/beauty/pro/png/04-calendar-month--default--light.png` | apps/zangar_pro/lib/ui/schedule_month_view.dart | GET /pro/appointments | частично | NEEDS_EXTENSION |  |
| `design/beauty/pro/png/05-detail-assigned--default--light.png` | нет | GET /pro/appointments/{id}, accept, decline | да | NOT_IMPLEMENTED |  |
| `design/beauty/pro/png/06-detail-accepted--default--light.png` | нет | GET, start; arrived/late/chat | частично | NOT_IMPLEMENTED | Ядро (start) есть |
| `design/beauty/pro/png/07-detail-arrived--default--light.png` | нет | CHECKED_IN | нет | BLOCKED |  |
| `design/beauty/pro/png/08-detail-in-progress--default--light.png` | нет | complete; add-on, chat | частично | NOT_IMPLEMENTED |  |
| `design/beauty/pro/png/09-addon-approval--default--light.png` | нет | add-on approval | нет | BLOCKED |  |
| `design/beauty/pro/png/10-detail-completed--default--light.png` | нет | GET /pro/appointments/{id} | да | NOT_IMPLEMENTED |  |
| `design/beauty/pro/png/11-late--default--light.png` | нет | late mark | нет | BLOCKED |  |
| `design/beauty/pro/png/12-no-show--default--light.png` | нет | POST /pro/appointments/{id}/no-show | нет | BLOCKED | Есть только у partner |
| `design/beauty/pro/png/13-cancel-reschedule--default--light.png` | нет | запрос переноса/отмены мастером | нет | BLOCKED |  |
| `design/beauty/pro/png/14-complete-confirm--default--light.png` | нет | POST /pro/appointments/{id}/complete | да | NOT_IMPLEMENTED |  |
| `design/beauty/pro/png/15-chats--default--light.png` | нет | чат | нет | BLOCKED |  |
| `design/beauty/pro/png/16-chat--default--light.png` | нет (пакет zangar_chat уже в Pro) | чат | нет | BLOCKED |  |
| `design/beauty/pro/png/17-income--default--light.png` | нет | GET /pro/income | нет | BLOCKED | Нет правил вознаграждения |
| `design/beauty/pro/png/18-income-period--default--light.png` | нет | GET /pro/income | нет | BLOCKED |  |
| `design/beauty/pro/png/19-profile--default--light.png` | нет; образец apps/zangar_pro/lib/shell/profile_screen.dart | GET /pro/me, PUT /pro/availability | частично | NOT_IMPLEMENTED |  |
| `design/beauty/pro/png/20-profile-edit--default--light.png` | нет | PUT /pro/me, фото | нет | BLOCKED |  |
| `design/beauty/pro/png/21-portfolio--default--light.png` | нет | портфолио CRUD | нет | BLOCKED |  |
| `design/beauty/pro/png/22-services--default--light.png` | нет | GET /pro/services | нет | BLOCKED |  |
| `design/beauty/pro/png/23-schedule--default--light.png` | нет | GET /pro/schedule | нет | BLOCKED |  |
| `design/beauty/pro/png/24-reviews--default--light.png` | apps/zangar_pro/lib/ui/reviews_screen.dart, review_card.dart | GET /pro/reviews | да (сводки нет) | NEEDS_EXTENSION | Другие модели |
| `design/beauty/pro/png/25-notifications--default--light.png` | apps/zangar_pro/lib/ui/notifications_screen.dart; zangar_design notifications_view.dart | /pro/notifications, devices, preferences | да | NEEDS_EXTENSION | Push зарегистрирован только в HS |
| `design/beauty/pro/png/26-invite--default--light.png` | нет | POST /pro/invite/accept; предпросмотр и отклонение | частично | BLOCKED | Без роли pro в Pro не войти; предпросмотра салона в API нет (D3) |
| `design/beauty/pro/png/27-workspace--default--light.png` | packages/zangar_workspaces | GET /pro/me (Beauty и HS) | да | REUSABLE | Pro не зависит от пакета |

## Control

Общее предусловие для всех Beauty-экранов с данными: web BFF проксирует только один backend (`bff/src/main/resources/application.properties`: `control.backend=${ZANGAR_HOME_SERVICES_URL}`, `ControlGateway.java`), а в приложении нет `ZANGAR_BEAUTY_URL`. Без этого ни один такой экран не заработает.

| Референс | Существующий код | Требуемый API | OpenAPI | Статус | Примечание |
|---|---|---|---|---|---|
| `design/beauty/control/png/desktop/dashboard-all-light.png` | apps/zangar_control/lib/shell/overview_screen.dart | HS overview + GET /control/summary | частично (сводного нет) | NEEDS_EXTENSION | Нужны фильтр направления и слияние |
| `design/beauty/control/png/desktop/dashboard-home-light.png` | apps/zangar_control/lib/shell/overview_screen.dart | эндпоинты HS Control | не Beauty | NEEDS_EXTENSION | Добавить только фильтр направления |
| `design/beauty/control/png/desktop/dashboard-beauty-light.png` | apps/zangar_control/lib/shell/overview_kpis.dart, overview_charts.dart | GET /control/summary | частично (нет динамики и категорий) | NOT_IMPLEMENTED |  |
| `design/beauty/control/png/desktop/salons-light.png` | apps/zangar_control/lib/ui/directory_screen.dart, business_screen.dart | GET /control/partners | да (нет рейтинга) | REUSABLE | Таблица и пейджер общие внутри приложения |
| `design/beauty/control/png/desktop/salon-detail-light.png` | apps/zangar_control/lib/ui/company_card_screen.dart | GET /control/partners/{id}, suspend/restore | да (обновления нет) | NEEDS_EXTENSION |  |
| `design/beauty/control/png/desktop/salon-create-light.png` | нет; образец apps/zangar_control/lib/ui/onboarding_screen.dart | POST /control/partners | да | NOT_IMPLEMENTED | Требует memberSubject вручную; роль business не выдаётся |
| `design/beauty/control/png/desktop/salon-branches-light.png` | нет | филиалы | нет | BLOCKED |  |
| `design/beauty/control/png/desktop/specialists-light.png` | apps/zangar_control/lib/ui/specialists_screen.dart | очередь модерации мастеров | нет (только в карточке салона) | BLOCKED |  |
| `design/beauty/control/png/desktop/specialist-detail-light.png` | apps/zangar_control/lib/ui/specialist_profile.dart | решение модерации | нет (только suspend/restore) | BLOCKED |  |
| `design/beauty/control/png/desktop/portfolio-light.png` | нет | модерация медиа | нет | BLOCKED |  |
| `design/beauty/control/png/desktop/services-light.png` | нет | список и модерация услуг | частично (только в карточке салона, suspend/restore) | BLOCKED |  |
| `design/beauty/control/png/desktop/categories-light.png` | apps/zangar_control/lib/ui/catalog/catalog_categories.dart | categories CRUD | нет (только чтение активных) | BLOCKED |  |
| `design/beauty/control/png/desktop/category-edit-light.png` | apps/zangar_control/lib/ui/catalog_category_form.dart | categories CRUD | нет | BLOCKED |  |
| `design/beauty/control/png/desktop/appointments-light.png` | apps/zangar_control/lib/ui/orders_screen.dart, orders_paged_view.dart | GET /control/appointments | да (нет поиска) | NEEDS_EXTENSION | Другие модели и статусы |
| `design/beauty/control/png/desktop/appointments-history-light.png` | apps/zangar_control/lib/ui/orders_screen.dart | то же, from/to/page | да | NEEDS_EXTENSION |  |
| `design/beauty/control/png/desktop/appointment-detail-light.png` | apps/zangar_control/lib/ui/order_detail_screen.dart | GET /control/appointments/{id} | да (нет истории оплаты) | NEEDS_EXTENSION |  |
| `design/beauty/control/png/desktop/reviews-light.png` | apps/zangar_control/lib/ui/reviews_screen.dart, review_table.dart | GET /control/reviews, PUT publication | да (нет отклонения с причиной) | NEEDS_EXTENSION |  |
| `design/beauty/control/png/desktop/complaints-light.png` | apps/zangar_control/lib/ui/ops/dispute_cases_view.dart | жалобы | нет | BLOCKED |  |
| `design/beauty/control/png/desktop/dispute-detail-light.png` | apps/zangar_control/lib/ui/dispute_screen.dart | спор | нет | BLOCKED |  |
| `design/beauty/control/png/desktop/restrictions-light.png` | нет | список ограничений | нет | BLOCKED | Есть только suspend/restore без списка |
| `design/beauty/control/png/desktop/restriction-new-light.png` | нет; образец apps/zangar_control/lib/ui/order_action_dialogs.dart | POST .../suspend | частично (салон, мастер, услуга; клиента нет) | NOT_IMPLEMENTED |  |
| `design/beauty/control/png/desktop/audit-light.png` | apps/zangar_control/lib/ui/admins/audit_view.dart | GET /control/audit-log | да | NEEDS_EXTENSION | Отдельный от HS источник |
| `design/beauty/control/png/desktop/domains-light.png` | нет | HS GET/PUT /api/v1/control/verticals/{code} | не Beauty (есть в HS) | NOT_IMPLEMENTED | UI нет; BFF уже проксирует |
| `design/beauty/control/png/desktop/domain-cities-light.png` | нет; образец apps/zangar_control/lib/ui/catalog/catalog_cities.dart | HS verticals.cities | не Beauty (есть в HS) | NOT_IMPLEMENTED |  |
| `design/beauty/control/png/desktop/domain-companies-light.png` | нет | подключение компаний | нет | BLOCKED |  |
| `design/beauty/control/png/desktop/domain-flags-light.png` | нет | feature-flags /api/v1/control/feature-flags | нет (отдельный сервис) | NOT_IMPLEMENTED | Сервис не развёрнут; BFF до него не ходит |
| `design/beauty/control/png/desktop/domain-rules-light.png` | нет | комиссия и правила отмены | нет | BLOCKED |  |
| `design/beauty/control/png/desktop/domain-notifications-light.png` | apps/zangar_control/lib/ui/settings/notification_settings_screen.dart | настройки уведомлений Beauty | нет | BLOCKED |  |
| `design/beauty/control/png/desktop/state-loading-light.png` | zangar_design states.dart | - | не нужен | REUSABLE |  |
| `design/beauty/control/png/desktop/state-empty-light.png` | zangar_design states.dart | - | не нужен | REUSABLE |  |
| `design/beauty/control/png/desktop/state-error-light.png` | zangar_design states.dart | - | не нужен | REUSABLE |  |
| `design/beauty/control/png/desktop/state-offline-light.png` | zangar_design states.dart | - | не нужен | REUSABLE |  |
| `design/beauty/control/png/desktop/state-partial-light.png` | нет | поведение клиента | не нужен | NOT_IMPLEMENTED |  |

## Дефекты, на которые ссылается матрица

- D1: `services/beauty/.../appointment/infrastructure/AppointmentReadRepository.java:71` и `:84` - `ORDER BY a.slot_start` (по возрастанию) `LIMIT 200` (`ListLimits.java:5`). После 200 записей салон и мастер видят только самые старые; новые исчезают.
- D2: `SlotsService.java:81-83` передаёт `excludeAppointmentId=null`, а параметра исключения в slots API нет; `apps/zangar_business/lib/beauty/beauty_api.dart:106-114` поэтому не предлагает время, пересекающееся с переносимой записью у того же мастера.
- D3: вход в `zangar-pro` требует уже имеющуюся роль `pro` (`platform/identity/README.md:51`), а роль выдаётся только после `POST /pro/invite/accept`. Для нового мастера получается замкнутый круг.
- D4: Business Beauty не имеет ленты уведомлений, настроек push и безопасности; push регистрируется только в HS (`apps/zangar_business/lib/main.dart:38`).
