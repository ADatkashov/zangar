# Beauty backend: матрица возможностей

ZANGAR-BEAUTY. Срез: `dd2b56af`. Только `services/beauty`; приложения, BFF Control, identity и инфраструктура не проверялись.
Метод: чтение кода, миграций и тестов. **Тесты не запускались**: VERIFIED значит «в репозитории есть тест, который это проверяет», а не «прошёл сейчас». PRODUCTION READY не присвоен ни одной строке.
Пути указаны от `src/main/java/com/zangar/beauty/`, тесты - от `src/test/java/com/zangar/beauty/`.
P0: потеря данных, безопасность, двойная запись. P1: блокирует совместный запуск. P2/P3: не блокирует.

**Итог: P0 по коду не найдено.** Двойная запись закрыта exclusion constraints (`V3__appointments.sql`) и advisory lock салона (`appointment/infrastructure/SlotRepository.java`).

## Дефекты

Обновление после среза (2026-12-30): B1 и B4 исправлены, с тестами (`CrossRoleLifecycleApiTest.aDecliningSpecialistHandsTheVisitBackToTheSalon`, `SealedUploadsTest`, `SealedUploadApiTest`); на DEV ещё не развёрнуто. B1 воспроизведён тестом до исправления. Уже загруженные фото не перекодируются. B2 исправлен на сервере: салон задаёт мастеров услуги (`PUT /partner/services/{id}/specialists`, `ServiceSpecialistApiTest`), услуга без списка доступна всем; экрана в Business ещё нет. B9 исправлен вместе с B1, B7 исправлен (`CrossRoleLifecycleApiTest.movingAConfirmedVisitToASpecialistAssignsIt`).

| ID | P | Дефект и сценарий отказа | Доказательство |
|---|---|---|---|
| B1 | P1 | **Отказ мастера от записи не работает.** `POST /pro/appointments/{id}/decline`: UPDATE обнуляет `specialist_id`, затем запись перечитывается со scope `a.specialist_id = :specialist`, строк нет, 404 `appointment_not_found`, транзакция откатывается. Мастер не может отказаться ни из одного статуса. Теста нет | `appointment/application/AppointmentTransitions.java:87-93`, `appointment/infrastructure/AppointmentScope.java:28`, `AppointmentWriteRepository.java:159` |
| B2 | P1 | **Любой мастер получает любую услугу.** Клиент записывает маникюр к барберу; «любой мастер» считает ёмкость по всем мастерам | `salon/application/SalonBookingQueryService.java:49`; в миграциях нет связи услуга-мастер |
| B3 | P1 | **Цена «от» не имеет итоговой суммы.** Услуга «от 5000», фактически 8000: салон может подтвердить только 5000, иначе 409 `amount_mismatch`; выручка в отчётах занижена | `payment/infrastructure/PaymentRepository.java:16`, `payment/application/PartnerPaymentService.java:36`, `reports/infrastructure/ReportRepository.java:81` |
| B4 | P1 | **Фото отдаются с исходными метаданными** (GPS, устройство): при подтверждении читаются только первые байты, файл не перекодируется. Действует при включённом хранилище | `media/infrastructure/S3PhotoStorage.java:106-129` |
| B5 | P1 | Роль `business` владельцу салона Beauty не выдаёт: Control создаёт только `partner_member`; без ручной роли кабинет отвечает 403 | `partner/application/ControlPartnerService.java:35`; выдаётся только `pro` (`partner/application/ProRoleService.java`) |
| B6 | P1 | Закрыто на DEV: удаление аккаунта доходит до Beauty через глобальный канал (ADR-025); живая запись удерживает удаление, после отмены данные стираются. Блокировка клиента — #1299. В PROD канала нет | run 53196557202 (2027-01-01) |
| B7 | P2 | Перенос `confirmed` с выбором мастера оставляет статус `confirmed` с `specialist_id`: записи нет в списке Pro, начать нельзя, пока салон отдельно не вызовет `assign` | `appointment/domain/AppointmentLifecycle.java:35`, `AppointmentReadRepository.java:78`, `AppointmentTransition.java:11,13` |
| B8 | P2 | Прежний мастер не узнаёт, что визит передан другому: feed, realtime и push адресуются по текущему `specialist_id` | `notifications/infrastructure/Audience.java:17`, `V7__push_notifications.sql`, `realtime/infrastructure/SignalRepository.java` |
| B9 | P2 | Проявится после исправления B1: клиент получит push «Запись отклонена», хотя запись вернулась в `confirmed` | `notifications/infrastructure/FcmProvider.java:80`, `V7__push_notifications.sql` (ветка `client`) |
| B10 | P2 | Ограничение мастера Control не трогает его будущие записи и не уведомляет салон и клиента; мастер получает 403, визит остаётся на нём | `oversight/application/ModerationService.java`, `security/TenantAccess.java` |
| B11 | P2 | `pending` не истекает до времени визита (`pending-ttl=PT0S`), лимит 10 на аккаунт, горизонт 60 дней: несколько аккаунтов занимают календарь салона | `appointment/application/BookingSettings.java:23` |
| B12 | P2 | Названия услуг в уведомлениях и отзывах всегда `ru`; кабинеты салона и мастера не принимают `lang` | `NotificationFeedRepository.java:34`, `appointment/infrastructure/ReviewRows.java:15` |
| B13 | P3 | Presigned PUT остаётся действительным после `confirm` (TTL 5 мин): проверенный файл можно перезаписать | `media/infrastructure/S3PhotoStorage.java` |
| B14 | P3 | Владелец салона может записаться к себе, завершить визит и оставить отзыв; защита только ручная модерация | `appointment/application/AppointmentReviewService.java:33` |
| B15 | P2 | **Пока сервис флагов спит, кабинет салона отвечает «Beauty отключён».** Запрос кабинета ждёт флаг 3 с и при молчании получает 403 `feature_disabled` вместо 503 `direction_unavailable`. Наблюдалось на DEV (Beauty DEV Demo, 2026-12-31; флаги в БД включены) | `featureflags/api/PartnerFeatureFlagInterceptor.java`, `featureflags/infrastructure/HttpFeatureFlagProvider.java` |

B3, server side (2026-12-31). Owner rules: fixed and "from" prices both stay, fixed is the default; the client sees the
minimum and why it may change; an increase needs the client's consent before the work; without it the last agreed amount,
else the booked price, is due; completing a visit never waits for that consent; payment is direct to the salon. The server
keeps the agreed amount across newer proposals and refuses to propose or accept once the visit is completed. Missing: app
screens, including the explanation of why a "from" price may change; the per-service report still shows booked prices.

## Каталог

| Возможность | Статус | Доказательство | Разрыв | P |
|---|---|---|---|---|
| Категории ru/kk/en | VERIFIED | 8 категорий в `V2__beauty_core.sql`; `ApiSecurityTest.consumerCanReadSeededCategories`, `CatalogApiTest` | нет управления из Control (создать, отключить, порядок) | P2 |
| Услуги салона (цена, длительность, буфер, ru/kk/en) | VERIFIED | `CatalogApiTest`; `catalog/domain/ServiceWrite.java` | kk/en необязательны; нет групп и порядка | P3 |
| Варианты услуг | NOT IMPLEMENTED | нет таблиц и API | | P2 |
| Дополнения (add-ons) | NOT IMPLEMENTED | то же | | P2 |
| Параметры услуг (длина волос и т.п.) | NOT IMPLEMENTED | то же | | P2 |
| Галерея услуги, фото мастера, логотип | VERIFIED | `MediaApiTest` | B4, B13; нет модерации фото | P1 |

## Салоны и мастера

| Возможность | Статус | Доказательство | Разрыв | P |
|---|---|---|---|---|
| Салон (создание Control, профиль) | PARTIALLY IMPLEMENTED | `ControlPartnerService`, `SalonEditApiTest` | нет описания, телефона; город и timezone не меняются через API; город не сверяется со справочником; B5 | P1 |
| Сети и филиалы | NOT IMPLEMENTED | `partner_member.subject` - первичный ключ (`V2__beauty_core.sql`) | один аккаунт - один салон | P2, P1 если входит в запуск |
| Частный мастер как тип, самостоятельный онбординг | NOT IMPLEMENTED | нет типа у `partner` | | P2 |
| Роли внутри салона (админ, менеджер) | NOT IMPLEMENTED | нет API участников | только один участник, созданный Control | P2 |
| Мастера: создать, изменить, деактивировать | VERIFIED | `SalonEditApiTest`, `TimeOffConflictApiTest` | | |
| Приглашение и привязка аккаунта, роль `pro` | VERIFIED | `SpecialistInviteApiTest`, `ProRoleGrantApiTest` | | |
| Связь услуга-мастер | NOT IMPLEMENTED | B2 | | P1 |
| График и перерывы мастера | VERIFIED | `V21`, `SpecialistScheduleApiTest` | только недельный шаблон; нет смен по датам и праздников | P2 |
| Отпуск / отсутствие | VERIFIED | `TimeOffConflictApiTest` | нет причин-типов и согласования | P3 |
| Переключатель доступности | VERIFIED | `BookingRulesApiTest` | выключить нельзя при любой будущей записи: «сегодня не принимаю» недоступно (`BusinessSpecialistService.java:53`) | P2 |
| Индивидуальная цена и длительность | NOT IMPLEMENTED | нет колонок | | P2 |
| Портфолио | NOT IMPLEMENTED | только одно фото мастера | | P2 |

## Поиск

| Возможность | Статус | Доказательство | Разрыв | P |
|---|---|---|---|---|
| Поиск по городу, категории, тексту, «свободно сегодня» | VERIFIED | `PublicSalonApiTest.guestsSearchFilterSortAndPage`, `availableTodayNeedsAMasterAndWorkingTime` | | |
| Сортировки `rating`, `name`, `distance` | VERIFIED | `salon/infrastructure/SalonRepository.java:61` | нет сортировки по цене и ближайшему времени | P2 |
| Фильтры цены, рейтинга, даты, расстояния, мастера-услуги | NOT IMPLEMENTED | `salon/domain/SalonSearch.java` | | P2 |
| Масштаб поиска | PARTIALLY IMPLEMENTED | `SalonRepository.java:25` - до 1000 совпадений, пагинация в памяти | | P2 |
| Избранные салоны | VERIFIED | `PublicSalonApiTest.favoritesAreIdempotentAndPrivate` | избранных мастеров нет | P3 |
| Города и гео | PARTIALLY IMPLEMENTED | `city` - slug по regex, `city_id` (`V15`), `CityMoveTest` | нет справочника и стран; по умолчанию `almaty` (`catalog/domain/Cities.java`); валюта только KZT | P2 |

## Booking engine

| Возможность | Статус | Доказательство | Разрыв | P |
|---|---|---|---|---|
| Слоты (длительность, буфер, шаг 15 мин, мин. 30 мин, 60 дней) | VERIFIED | `AppointmentApiTest.slotsRespectDurationBufferAndDatabaseExclusion`; `BookingPolicy.java:12-13` | параметры не настраиваются по салону | P3 |
| Выбор мастера и «любой мастер» | VERIFIED | `CapacityApiTest.anyMasterBookingKeepsOneMasterReserved`, `concurrentAnyMasterBookingsNeverOverbook` | B2 | P1 |
| Ближайшее время (салон, мастер) | VERIFIED | `PublicBookingApiTest` | нет поиска ближайшего по городу | P2 |
| Защита от двойной записи | VERIFIED | `BookingConcurrencyApiTest`, `CapacityApiTest`, `TimeOffConflictApiTest.bookingAndTimeOffCannotBothWin` | нет удержания слота на время оформления | P2 |
| Идемпотентность создания | VERIFIED | `parallelRetriesWithOneIdempotencyKeyCreateOneBooking`, `createIsIdempotentAndRejectsKeyReuseWithDifferentPayload` | переходы без ключа, только `expectedVersion` (необязателен) | P3 |
| Запись, введённая салоном | VERIFIED | `WalkInApiTest` | не связывается с аккаунтом клиента | P3 |
| Несколько услуг подряд у одного мастера (до 10, до 480 мин) | VERIFIED | `MultiServiceApiTest` | | |
| Разные мастера, параллельные сегменты, кабинеты, оборудование | NOT IMPLEMENTED | один `specialist_id` на визит | | P2 |

## Жизненный цикл

| Возможность | Статус | Доказательство | Разрыв | P |
|---|---|---|---|---|
| Confirm, decline салоном, assign | VERIFIED | `AppointmentApiTest`, `BookingConcurrencyApiTest` | | |
| Accept, start, complete мастером | VERIFIED | `AppointmentApiTest`, `ReviewApiTest`, `BookingRulesApiTest` | | |
| Decline мастером | VERIFIED | `CrossRoleLifecycleApiTest.aDecliningSpecialistHandsTheVisitBackToTheSalon` | | |
| No-show | VERIFIED | `AppointmentApiTest` | только салон; нет санкций и учёта по клиенту | P2 |
| Отмена клиентом / салоном | VERIFIED | `BookingConcurrencyApiTest`, `VersionAndConflictApiTest`, `CrossRoleLifecycleApiTest` | окно отмены по умолчанию 0; у салона нет причины отмены | P2 |
| Перенос | VERIFIED | `VersionAndConflictApiTest`, `CapacityApiTest.concurrentReschedulesNeverOverbook` | B7 | P2 |
| Замена мастера | PARTIALLY IMPLEMENTED | только через перенос с `specialistId`; `assign` лишь из `confirmed` | B8 | P2 |
| Подтверждение завершения клиентом | VERIFIED | `ReviewApiTest` | | |
| Истечение `pending` | VERIFIED | `BookingRulesApiTest.unansweredRequestsExpireAndReleaseTheTime` | B11 | P2 |
| Незакрытые прошедшие визиты | NOT IMPLEMENTED | `confirmed`/`in_progress` остаются навсегда (`PendingExpiry` берёт только `pending`) | | P2 |
| История переходов | IMPLEMENTED | `appointment_event` | | |

## Расписания, цены, оплата

| Возможность | Статус | Доказательство | Разрыв | P |
|---|---|---|---|---|
| Часовой пояс салона | PARTIALLY IMPLEMENTED | `partner.timezone`, расчёт слотов в `SlotsService` | только при создании; перехода DST тестом не проверяли | P3 |
| Изменение расписания при будущих записях | VERIFIED | `BookingRulesApiTest.workingTimeCannotBeTakenFromUnderActiveBookings`, `SpecialistScheduleApiTest.aChangeThatWouldStrandABookingIsRefused` | только отказ, без мастера массового переноса | P3 |
| Снимок цены и длительности | VERIFIED | `appointment_item` (`V8`); `MultiServiceApiTest.sumsPriceAndTimeAndKeepsTheSnapshot` | B3 | P1 |
| Скидки, акции, промокоды, лояльность | NOT IMPLEMENTED | нет модели | решение владельца 2026-12-30 о промокодах бизнеса в Client требует backend | P2, P1 если промокоды в запуске |
| Прямая оплата с подтверждением салона | VERIFIED | `PaymentApiTest`, гонки в `BookingConcurrencyApiTest`; триггеры `V8` | нет отмены ошибочного подтверждения и возврата; B3 | P2 |
| Онлайн-оплата | NOT IMPLEMENTED | | вне прямой оплаты; решение владельца | P3 |

## CRM, отзывы, споры

| Возможность | Статус | Доказательство | Разрыв | P |
|---|---|---|---|---|
| Имя и маскированный телефон клиента, стирание | VERIFIED | `V20`, `ClientContactApiTest` | | |
| CRM, история клиента, заметки, чёрный список | NOT IMPLEMENTED | только счётчики `uniqueClients`/`returning` | | P2 |
| Отзывы только после визита | VERIFIED | `ReviewApiTest.reviewAndConfirmationRequireCompletedOwnAppointment` | B14 | P3 |
| Модерация публикации | VERIFIED | `ReviewApiTest...publishesOnlyThroughControl` | | |
| Ответы салона, жалобы | NOT IMPLEMENTED | нет API | | P2 |
| Споры | PARTIALLY IMPLEMENTED | только статус платежа `disputed` | Control не видит очередь споров и не может отменить или изменить запись | P2 |
| Чат | NOT IMPLEMENTED | | | P2 |

## Уведомления, аналитика, безопасность, метрики

| Возможность | Статус | Доказательство | Разрыв | P |
|---|---|---|---|---|
| Лента уведомлений по ролям | VERIFIED | `NotificationApiTest` | B12 | P2 |
| Push | PARTIALLY IMPLEMENTED | `PushWorker`, `PushApiTest`; выключен по умолчанию | только Android (`DeviceService.java:25`, `CHECK platform='android'`); одно напоминание за 1 ч | P1 если iOS в запуске |
| Realtime (polling с курсором) | VERIFIED | `ReportAndRealtimeApiTest.theChangeFeedIsScopedAndReplaysFromTheCursor` | B8; `pro` без теста | P3 |
| Отчёт салона, аналитика Control | VERIFIED | `ReportAndRealtimeApiTest`, `ControlModerationApiTest.dashboardCounts...` | нет загрузки мастеров; B3 | P2 |
| JWT, deny-by-default, аудитория Control, права операторов | VERIFIED | `JwtValidationTest`, `ApiSecurityTest`, `EndpointAuthorizationGuardTest`, `ControlOperatorApiTest` | | |
| Изоляция салонов и клиентов | VERIFIED | `AppointmentApiTest.crossTenantAndWrongRoleActionsAreRejected`, `CrossRoleLifecycleApiTest`, `MediaApiTest.crossTenantMediaIsRejected`, `PaymentApiTest.foreignConsumers...` | изоляции филиалов нет, так как нет филиалов | |
| Аудит действий Control | VERIFIED | `V10`, `ControlModerationApiTest` | изменения цен и расписаний салоном не аудируются | P3 |
| Блокировка клиента оператором | IMPLEMENTED | `V42`, `ClientBlockApiTest`, `ShardRoutingApiTest` | нет экрана в Control; блок Home Services на Beauty не переносится; на DEV не проверено | P2 |
| Rate limit | VERIFIED | `RateLimitApiTest` | в памяти инстанса; не покрыты walk-in, отзывы вне `/consumer/appointments`, авторизованный каталог (`RateLimitInterceptor.java:63`); число proxy hops на DEV/PROD не проверено | P2 |
| Feature flags, fail-closed | VERIFIED | `FeatureFlagGateTest`, `DirectionGateApiTest` | недоступность flag-сервиса закрывает салону и чтение своих записей (`/partner/**`) | P2 |
| Метрики | IMPLEMENTED | Actuator/Prometheus, `AppointmentMetrics`, `zangar.beauty.rate_limited`, `notifications.push` | алерты в `monitoring/alerts.yml` только про партиции: нет алертов на ошибки записи, push, истечение, стирание | P2 |

## Порядок работ

1. B1 с тестом на decline мастера (и тексты уведомлений B9).
2. Связь услуга-мастер в слотах, записи, назначении и переносе (B2); индивидуальные цена и длительность можно добавить в ту же модель позже.
3. Итоговая сумма визита для цены «от», согласие клиента, отчёты (B3).
4. Жизненный цикл аккаунта и роли: удаление и блокировка клиента (B6), роль `business` (B5); вместе с Identity.
5. Очистка метаданных фото (B4), затем B7/B8 (замена мастера).

Вопросы владельцу: входят ли в запуск сети и филиалы, iOS push, промокоды. От ответа зависит их приоритет.
