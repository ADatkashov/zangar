# Beauty backend: аудит

Основание: `services/beauty`, `main` `7ebecaf`; draft PR #1021 только прочитан.

## Проверки

- `./gradlew test` на копии `services/beauty` вне репозитория, PostgreSQL 16 в Testcontainers: **133 теста, 0 failures, 0 errors, 0 skipped**. В копии добавлено зеркало Maven (Maven Central отвечал 429).
- Дефекты с пометкой «запуск» воспроизведены временным тестом на той же копии. Репозиторий не изменялся.
- Не проверялось: тесты PR #1021, DEV-стенд, реальные FCM/S3/Keycloak.
- Развертывание (по `docs/production/beauty/PROGRESS.md`, не проверялось): сервис `zangar-dev-beauty` на DEV; салонов и записей там не было, signed-in сценарии не проверены. READY ниже означает «реализовано и покрыто тестами», не «проверено в работе».

## Статусы возможностей

Пути относительно `services/beauty/src/main/java/com/zangar/beauty`.

| Возможность | Статус | Основание и пробелы |
|---|---|---|
| Салоны и частные мастера | NEEDS_EXTENSION | `partner/`, создание только Control (`partner/api/control/ControlPartnerController.java:22`). Частный мастер = салон с одним мастером: отдельного типа, self-onboarding и связки «владелец он же мастер» как сценария нет; описания и телефона салона нет |
| Сети и филиалы | NOT_IMPLEMENTED | `partner_member.subject` PK (V2): один аккаунт - один салон |
| Выбор мастера | NEEDS_EXTENSION | работает (`appointment/application/SlotsService.java:57-101`, `CapacityApiTest`); нет связи услуга-мастер: любой мастер выполняет любую услугу |
| Запись на дату и время | READY (в коде; под runtime-ролью не работает, дефект 0) | `ClientAppointmentService.java:47`, сетка 15 мин, горизонт 60 дней (`BookingPolicy.java:12-13`), `AppointmentApiTest`. Минимального времени до визита нет |
| Длительность процедур | READY | `duration_minutes` + `buffer_minutes`, снимки в записи. Индивидуальной длительности мастера нет |
| График и свободные слоты | NEEDS_EXTENSION | только расписание салона, один интервал в день; отсутствия мастера есть (`SpecialistTimeOffService.java:29`); нет смен мастера, перерывов, праздников, ночных смен |
| Несколько процедур сразу | NEEDS_EXTENSION | до 10 услуг, один салон, один мастер, подряд, <=480 мин (`MultiServiceApiTest`); параллельные/разные мастера - нет |
| Защита от двойной записи | READY | V3 exclusion constraints + advisory lock + `Occupancy`; `CapacityApiTest` (гонки). См. дефект 1 (емкость после выключения мастера) |
| Перенос и отмена | NEEDS_EXTENSION | есть (`AppointmentTransitions.java:35`); нет политики отмены, окна, штрафа; клиент не может сменить мастера; дефекты 3, 7, 8 |
| Портфолио | NOT_IMPLEMENTED | есть только галерея услуги и фото мастера |
| Прайс-листы | NEEDS_EXTENSION | услуги с ценой `fixed/from`; нет групп, порядка, add-ons, цен мастера |
| Скидки, акции, лояльность | BLOCKED (скидки платформы и лояльность), NOT_IMPLEMENTED (скидки салона) | ADR-014: маркетинг внутри Home Services, нужен API/извлечение модуля; правил лояльности нет |
| Повторная запись | NOT_IMPLEMENTED | backend-поддержки нет; клиент может повторить обычным POST, данные услуг есть в записи |
| Напоминания | NEEDS_EXTENSION | один push за 1 час клиенту и мастеру (`notifications/infrastructure/PushWorker.java:80-94`), только android и при `notifications.push.enabled`; нет настроек, in-app/SMS |
| Рабочие места и оборудование | NOT_IMPLEMENTED | |
| Управление загрузкой мастеров | NOT_IMPLEMENTED | есть только available/time-off/assign; отчетов загрузки и календаря нет |
| Финансовая аналитика салона | NOT_IMPLEMENTED | есть оплата по визиту; сводка только для Control (`/control/summary`) |
| Отзывы и рейтинг | READY | `ReviewApiTest`, модерация публикации, рейтинг салона только по опубликованным. Нет ответа салона, рейтинга мастера в публичной карточке |
| Избранное | READY | `salon/api/client/FavoriteSalonController.java:26-39` (салоны; мастеров нет) |
| Уведомления | NEEDS_EXTENSION | лента + FCM outbox (`NotificationApiTest`, `PushApiTest`); нет iOS, SMS, чата, realtime; дефект 6 |
| Оплата и комиссия | READY для direct (комиссия 0); BLOCKED для online | `payment/`, `PaymentApiTest`, ADR-019. ADR-013 применяется «when checkout exists»; нужен PSP и решение владельца. Дефект 10 |
| Модерация | NEEDS_EXTENSION | suspend/restore и audit (`ControlModerationApiTest`); нет жалоб, разрешения споров, верификации мастера, модерации фото |
| Роли, права, изоляция | NEEDS_EXTENSION | JWT-роли, tenant из subject, operator permissions, `EndpointAuthorizationGuardTest`, `ApiSecurityTest`; нет ролей внутри салона (ADR-015 принят для Home Services) и добавления сотрудников |
| Масштабируемость | NEEDS_EXTENSION | stateless, pool 5; нет city_id/шардирования, списки без пагинации, поиск в памяти; V13 (PR #1021) партиционирует только журналы |
| Чат | NOT_IMPLEMENTED | в Home Services есть образец (ADR-022), код не переиспользуется между сервисами |
| Жалобы и споры | NOT_IMPLEMENTED | только статус `disputed` у оплаты |

REUSABLE как есть из других сервисов: Identity (Keycloak realm, phone OTP) и сервис feature flags (ADR-023). Паттерны Home Services (чат, маркетинг, комиссия) переносить по ADR, не через общий код или SQL.

## Дефекты и риски

Пути относительно `services/beauty/src/main/java/com/zangar/beauty`.

| № | Серьезность | Где | Сценарий отказа | Проверка |
|---|---|---|---|---|
| 0 | **критическая** | `services/beauty/src/main/resources/ops/runtime-grants.sql` (нет `GRANT USAGE ON SEQUENCE appointment_event_id_seq`) | Под runtime-ролью `beauty_app` любой INSERT в `appointment_event` дает `permission denied for sequence appointment_event_id_seq`: создание, отмена, перенос и все переходы записи откатываются. Тесты API не ловят (superuser контейнера), `check-runtime-grants.sql` это право не проверяет. Исправление есть только в PR #1021; его стоит вынести отдельным маленьким hotfix (grant + проверка) и повторить шаг grants на DEV | запуск: PostgreSQL 16, V1-V12 + `runtime-grants.sql`, `SET ROLE beauty_app`, INSERT |
| 1 | высокая | `partner/application/BusinessSpecialistService.java:55-62`, `ProSpecialistService.java:30` | Мастер с назначенной записью выключается (`available=false`): 204, запись остается `assigned` на недоступного мастера; он выпадает из расчета емкости, клиенту ничего не сообщается | запуск (путь business; путь pro - чтение) |
| 2 | высокая | `appointment/infrastructure/AppointmentReadRepository.java:71,84`; `ListLimits.java:5` | Списки партнера и мастера: `ORDER BY slot_start ASC LIMIT 200` без пагинации. После 200 записей истории новые и будущие не видны. Воспроизведено: 201 запись, предстоящей в ответе нет | запуск (партнер) |
| 3 | высокая | `appointment/domain/AppointmentTransition.java:13-14,19-20` | Визит через 2 дня можно start и complete сейчас; затем клиентский отзыв принят (201) и открывается оплата. Накрутка отзывов и ложные завершения; слот освобождается для повторной продажи | запуск (business + отзыв) |
| 4 | высокая | `partner/application/BusinessScheduleService.java:29` | PUT расписания без lock и без проверки записей: расписание очищено (204), активная запись остается вне рабочих часов | запуск |
| 5 | средняя | `web/GlobalExceptionHandler.java:59` | Битый JSON и отсутствие `date` в `/slots` дают 500 `internal_error` вместо 400: ложные алерты, клиентские ретраи | запуск |
| 6 | средняя | `db/migration/V5__notification_state.sql:4`; `notifications/infrastructure/NotificationFeedRepository.java:72-75` | Один человек - клиент и владелец салона: «прочитано» в Client помечает прочитанными уведомления Business (пропущенная запись) | запуск |
| 7 | средняя | `appointment/domain/AppointmentTransition.java:7` | Клиент отменяет после начала времени визита (confirmed/assigned): 200; салон не может зафиксировать no-show | запуск |
| 8 | средняя | `appointment/application/AppointmentTransitions.java:44` | Салон деактивировал услугу: перенос уже существующей записи дает 404 `service_not_found` (по чтению то же при suspend услуги/салона) | запуск (деактивация) |
| 9 | средняя | `AppointmentTransition.java`, `ClientAppointmentService.java:47` | `pending` не истекает, лимита записей и защиты от no-show нет: набор аккаунтов занимает календарь салона на 60 дней (у одного subject запрещены только пересечения) | чтение |
| 10 | средняя | `payment/application/PartnerPaymentService.java:35-36` | Услуга «от 5000», фактически 8000: confirm с 8000 дает 409 `amount_mismatch`; реальную сумму записать нельзя, выручка искажается | чтение |
| 11 | средняя | `appointment/infrastructure/AppointmentRows.java`, `AppointmentView` | Салон и мастер не видят ни имени, ни телефона клиента: связаться или идентифицировать пришедшего нельзя (сознательное ограничение PII или пробел - решает владелец) | чтение |
| 12 | средняя (соответствие) | весь сервис | Нет удаления/анонимизации данных клиента (`consumer_subject`, причина отмены, комментарий отзыва); `table-ownership.yaml` в PR #1021 описывает удаление аккаунта только для Home Services | чтение (поиск по коду) |
| 13 | средняя | `salon/infrastructure/SalonRepository.java:25,36-38`; `salon/application/SalonQueryService.java:38-51` | Поиск берет до 1000 совпадений и пагинирует в памяти: `total` неверен после 1000; `availableToday` грузит занятость всех; CTE рейтингов агрегирует отзывы всех городов на анонимном endpoint без rate limit в сервисе | чтение |
| 14 | низкая-средняя | `featureflags/infrastructure/HttpFeatureFlagProvider.java:34,45` | Каждый `/partner/**` синхронно зовет flag service без кэша (до 3 с); его сбой или холодный старт выключает весь кабинет | чтение |
| 15 | средняя | `oversight/application/ModerationService.java:38` | Suspend мастера: назначенные записи остаются на нем, он получает 403, салон и клиент не уведомляются | чтение |
| 16 | низкая | `notifications/infrastructure/DeviceRepository.java:30-33` | Знающий чужой FCM token может перепривязать его и отключить push владельцу (перепривязка устройства намеренная) | чтение |
| 17 | низкая | `db/migration/V3__appointments.sql` | Нет индекса `specialist_time_off(partner_id, …)` | чтение |
| 18 | низкая | `appointment/domain/Occupancy.java:16` | При превышении `SEARCH_LIMIT` слот объявляется занятым; в большом салоне возможны ложные отказы | чтение |
| 19 | низкая | `SpecialistRepository.java:24` и DTO `verified` | Поле `verified` отдается, но нигде не выставляется: всегда false | чтение |

## Приоритет исправлений до запуска

0. Дефект 0: без него запись на DEV не работает.
1. Дефекты 1-4 (целостность записи и видимость календаря).
2. Дефекты 6, 7, 5; политика отмены/no-show/TTL pending (нужны значения от владельца).
3. Дефекты 10, 12 и решение по контактам клиента (11).

## Конфликты с параллельной работой

- PR #1021 занимает V13 и меняет `application.yml`, `application-migrate.yml`, grants, тесты `RuntimeGrantsTest`/`MigrationRoleIsolationTest`. Новые миграции Beauty - только после него.
- Дефект 0 исправлен внутри PR #1021 (вместе с V13); при отдельном hotfix согласовать с его автором, чтобы не получить конфликт в `runtime-grants.sql` и `check-runtime-grants.sql`. Состояние прав на самом DEV не проверялось.
