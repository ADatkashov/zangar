# Аудит: что платформа и Home Services дают домену Beauty

Основа: main `7ebecaf`; draft PR #1021 = `claude/zealous-davinci-dkx1ic` @ `52326d4` (читался без checkout).
Метод: чтение кода и документов. Тесты, DEV и Keycloak не запускались. Выводы, которые не проверены, помечены «вывод».
Внутренности бронирования Beauty не аудировались.

Сокращения: HS = `services/home-services/src/main`, B = `services/beauty/src/main`, J = `java/com/zangar/{homeservices|beauty}`, M = `resources/db/migration`.

Статусы: READY (работает для Beauty, делать нечего) / REUSABLE (можно взять как есть; указано: библиотека, контракт, сервис или только шаблон для копирования) / NEEDS_EXTENSION / NOT_IMPLEMENTED / BLOCKED. READY/REUSABLE означает «есть в коде», не «развёрнуто и проверено».

## 0. Самое важное

1. **Удаление аккаунта может отключить Beauty-пользователя.** `HS J/account/infrastructure/AccountDeletionRepository.java`: `hasActiveOrders` смотрит только `booking_request`, `isStaffMember` только HS-таблицы `partner_member/specialist/control_operator`. `AccountDeletionService.execute` затем вызывает `identities.disableUser`. Значит, клиент с активной записью Beauty, а также владелец салона или мастер, существующий только в Beauty, будет отключён в общем Identity. Данные Beauty (subject, избранное, устройства, комментарии отзывов) не удаляются. Смягчение: sweeper выключен по умолчанию (`zangar.account-deletion.execute`). Включать его нельзя, пока нет участия Beauty.
2. **Блокировка клиента не действует в Beauty.** `HS J/clients/api/client/ClientBlockInterceptor.java` перехватывает только `POST /api/v1/booking-requests`; таблица `control_client_block` (HS M `V64`) в HS. В B проверки блокировки нет (поиск по коду). Подтверждается `docs/production/beauty/IMPLEMENTATION_PLAN.md` («Still open»).
3. **Риск `zangar-api-admin`** (раздел 1).
4. **Beauty без rate limit и maintenance-режима.** В B нет аналогов `HS J/web/{PublicReadRateLimitFilter,WriteRateLimitFilter}` и `HS J/settings/api/shared/MaintenanceFilter` (есть только лимит попыток invite-кода). При этом `GET /api/v1/public/**` анонимный (`B J/security/SecurityConfig.java`).

## 1. Identity и авторизация

| Возможность | Статус | Доказательства | Beauty сегодня | Рекомендация |
|---|---|---|---|---|
| Realm, роли `consumer/business/pro/control`, token contract | REUSABLE (контракт) | `platform/identity/contract/token-contract.md`, `keycloak/realms/` | Локальная проверка JWT, `roles`, `aud` | Core. Роли не дробить по доменам; доменное членство держать в БД домена |
| Resource-server security | REUSABLE (только шаблон) | `templates/spring-service`, `B J/security/SecurityConfig.java` | Копия, 98 общих строк из 117 (построчное сравнение после нормализации пакета) | Шаблон + contract-тесты. Общую Java-библиотеку вводить только отдельным ADR |
| OAuth-клиенты 4 приложений, audience Control | READY | `keycloak/realms/clients/zangar-{client,business,pro,control}.json` | `/control/**` требует `zangar-control-api` | Core |
| Выдача `pro` | READY в коде (`KC_*` заданы на DEV, run 52355043597; живого приглашения не было) | `clients/zangar-beauty-roles.json`, `kc_realm.py: reconcile_role_grants`, `B J/partner/infrastructure/KeycloakProRoleGranter.java` | Fine-grained: только map/unmap `pro`. PROGRESS.md здесь устарел | Остаточный риск описан в `platform/identity/README.md`: может менять `pro` любому пользователю |
| Выдача `business` владельцу салона | NEEDS_EXTENSION | Самозапись только при `zangar.business.enrollment` (dev/local): `kc_realm.py: desired_state`, `NativeAuthResourceProviderFactory.java:216` | `POST /control/partners` требует готовый `memberSubject` и роль не выдаёт | Core: нужен принятый путь онбординга компании (PROD без него не работает — вывод) |
| Роли внутри бизнеса (ADR-015: OWNER/MANAGER/STAFF/VIEWER, приглашения) | NOT_IMPLEMENTED в Beauty | HS `V50–V56`; `B M/V2__beauty_core.sql` `partner_member(subject PK, partner_id)` без роли | Любой участник = полный доступ | Beauty domain: копия шаблона ADR-015 в своей БД (ADR-015 прямо так и говорит) |
| Control-операторы (ADR-016) | REUSABLE как шаблон; уже скопировано | HS и B `J/operators/**`; B `V10__control_operators.sql`; bootstrap env `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` | Отдельные таблицы операторов и аудита, свой набор из 5 permissions | Сейчас оставить по домену. Цель: `control_operator` в `platform_db` (#1021 `DOMAIN_OWNERSHIP.md`), права проверяются локально по проекции. До этого оператора надо заводить и отключать дважды |

### 1.1. Находка безопасности: `zangar-api-admin`

Факты:
- `docs/production/beauty/PROGRESS.md`: в локальном тесте Keycloak клиент `zangar-api-admin` смог назначить realm-роль `control`. Не исправлено. Я этот тест не повторял.
- `clients/zangar-api-admin.json`: service account с `view-users, manage-users`; нужен HS для своих сессий/credentials, проверенного телефона и `disableUser` (`HS J/account/domain/IdentityAdminClient.java`).
- Секрет этого клиента передаётся в HS (`.github/workflows/home-services-deploy.yml`, шаг с `KC_ADMIN_CLIENT_ID=zangar-api-admin`).
- В HS 140 `@PreAuthorize("hasAuthority('ROLE_control')")` без проверки оператора против 32 выражений с `@operators.can` (ADR-016 «Rollout» это признаёт).
- Feature-flags control API проверяет только роль и audience (`services/feature-flags/.../flags/api/control`, `security/SecurityConfig.java`), а он управляет `beauty.partner_cabinet`.
- Beauty: кроме `GET /control/me`, endpoints требуют активного оператора (`@operators.can` / общая константа), поэтому одной роли `control` там мало.

Вывод (не проверен): компрометация HS или его секрета может дать полный Control-доступ, потому что `manage-users` позволяет и назначить роль, и управлять учётными данными; дальше нужен лишь вход через `zangar-control`.

Рекомендации (Core/Identity, вне объёма Beauty, блокер PROD): заменить `manage-users` на fine-grained permissions, как у `zangar-beauty-roles` (или вынести self-service в узкий Identity endpoint); добавить негативный тест «не может назначить control/business»; перевести оставшиеся HS-endpoints и feature-flags control на operator-permissions или эквивалентный второй слой.

## 2. Каталог, verticals, города

| Возможность | Статус | Доказательства | Beauty сегодня | Рекомендация |
|---|---|---|---|---|
| Реестр verticals (server-driven) | READY backend + Client; включение Beauty не сделано | HS `V85__verticals.sql` (`beauty` enabled=false, `vertical_city`), `J/verticals/**`, `apps/zangar_client/lib/verticals/` | Не участвует; в Client открывается только Home (по IMPLEMENTATION_PLAN) | Core (цель `platform_db`). Физически пока в HS: при падении HS Client показывает fallback только Home (`vertical_cards.dart`). Включать после готовности Client-экранов, через `PUT /control/verticals/beauty` |
| Каталог и категории | READY в Beauty (свой) | B `V2`, `V6`, `J/catalog/**`; HS `V13`, `V15` | Свои категории с `code`, услуги, галерея | Beauty domain. Универсальный каталог не делать (`domain-boundaries.md`) |
| Справочник городов | NEEDS_EXTENSION | HS `V14` таблица `city`, `V20`; `B J/catalog/domain/Cities.java` только regex и default `almaty` | Город — свободный slug, не сверяется со справочником | Core: сначала сверка по списку платформы (конфиг/снимок), позже реестр из #1021. Не делать вторую управляемую таблицу городов |
| Страны/регионы | NOT_IMPLEMENTED на main | #1021 `platform/db-routing/.../platform/V1__global_registry.sql` (`country/region/city`), не подключено | — | Core, `platform_db` |
| Валюта | NEEDS_EXTENSION (для мультистраны) | B `V2`, `V8`: `CHECK (currency='KZT')`; HS суммы в тенге | Только KZT | Сейчас норма. Мультивалюта — отдельный ADR |
| Timezone | READY в Beauty | `B J/partner/domain/PartnerRegistrationPolicy.java`, `partner.timezone` | Пояс салона | Beauty. HS жёстко `Asia/Almaty` (`HS J/shared/WireTime.java`) — не копировать; в Client при объединении списков учитывать offset из ответа |
| Локализация RU/KK/EN | REUSABLE (конвенция) | `B J/catalog/domain/Languages.java`, HS `J/shared/Defaults.java` | `title_ru/kk/en`, fallback ru | Конвенция; кода на переиспользование мало |

## 3. Геолокация и карты

| Возможность | Статус | Доказательства | Beauty сегодня | Рекомендация |
|---|---|---|---|---|
| Геокодер/reverse/route (ADR-010) | NEEDS_EXTENSION | `HS J/geo/**`, `/api/v1/me/geo/{search,reverse,route,cities}` | Хранит lat/lon салона, сортирует по расстоянию (haversine в `SalonRepository.java`) | Приложения могут звать HS geo API (привязка к боксу города). Не копировать провайдеров в Beauty |
| Открытие навигатора | REUSABLE (библиотека) | `packages/zangar_maps_launcher` | Есть lat/lon в ответах | Core package |
| Зоны/районы обслуживания | не требуется Beauty | HS `V70` | — | Остаётся в Home Services |
| Живая геопозиция мастера | не требуется | HS `J/tracking/**` | — | Home Services |

## 4. Жизненный цикл, realtime, чат, уведомления

| Возможность | Статус | Доказательства | Beauty сегодня | Рекомендация |
|---|---|---|---|---|
| Жизненный цикл заказа/записи | READY (раздельные) | HS `booking/orders`; B `J/appointment/**` | Свой lifecycle | Не объединять. Общий только словарь для UI |
| Единый список «мои заказы» | NOT_IMPLEMENTED | `/api/v1/me/orders` (HS) и `/api/v1/consumer/appointments` (B) раздельны | — | Client: объединение на клиенте из двух API; позже read-projection в platform-сервисе. Без общей таблицы |
| Realtime WebSocket (ADR-021) | NOT_IMPLEMENTED в Beauty; клиент REUSABLE | `HS J/realtime/**`, `V83`; `packages/zangar_realtime` (`client.dart`, `signal.dart`: topics `order`, `payment`, ...) | Нет; только опрос REST | Beauty domain: копия паттерна (своя `realtime_event` + `/ws` своего сервиса); в приложении второй `RealtimeClient`. Учесть: ещё одно DB-соединение на инстанс (ADR-021) |
| Чат (ADR-022) | NOT_IMPLEMENTED в Beauty; UI NEEDS_EXTENSION | `HS J/orderchat/**`, `V84`; `packages/zangar_chat/lib/src/api/{chat_api,http_chat_api}.dart` | Нет | UI/state пакета взять; `HttpChatApi` зашивает HS-пути (`/booking-requests`, `/pro/jobs`) — нужна параметризация или вторая реализация `ChatApi`. Данные чата — в БД Beauty |
| Push-контракт (ADR-012) | REUSABLE (контракт); Flutter NEEDS_EXTENSION | ADR-012; B `V7`, `J/notifications/**`; `PushWorker` шлёт `domain=beauty` | Свой outbox/worker/FCM; выключен по умолчанию (`NOTIFICATIONS_PUSH_ENABLED`). По ADR-012 каталог текстов/категории/preferences ещё не приведены (полноту соответствия я не проверял) | `zangar_push`: регистрация устройства во втором backend и маршрутизация `domain=beauty`; сейчас `firebase_transport.dart:24` обрабатывает стадии только `domain=='home'` |
| Лента уведомлений | NEEDS_EXTENSION | Оба сервиса имеют `/api/v1/{me,partner,pro}/notifications` | Есть (B `J/notifications`) | Клиент объединяет две ленты; unread считать суммой |
| Поддержка/обращения | NOT_IMPLEMENTED в Beauty | HS `V11`, `V22`, `V71`, `V78`, `J/support/**`; `support_request.booking_id` — FK на HS-заказ | Нет | Целевой вариант: поддержка как platform capability (domain + targetId без FK). Не добавлять второй helpdesk в Beauty без решения. MVP: категория `app/other` в HS с номером записи текстом |
| Споры | NOT_IMPLEMENTED в Beauty | HS `J/disputes/**` | `payment.status='disputed'` есть, процесса нет | Beauty domain |

## 5. Деньги

| Возможность | Статус | Доказательства | Beauty сегодня | Рекомендация |
|---|---|---|---|---|
| Прямая оплата (ADR-019) | READY backend (не проверено на DEV со входом) | `docs/payments/DIRECT_PAYMENT.md`; B `V8` `appointment_payment(_event)`, `J/payment/**` | Методы `cash/transfer/partner_qr`, commission CHECK=0 | Beauty domain. Расхождение с HS: методы `kaspi_qr/remote/cash/card_pos/other`; статусы и ручные возвраты различаются (в B нет returns). Выровнять wire-словарь до Client UI |
| PSP, webhooks, сохранённые методы | NOT_IMPLEMENTED (и в HS live-провайдера нет) | `HS J/payments/domain/PaymentProvider.java`, ADR-019 | — | Core capability «provider orchestration», заказ остаётся в домене (ADR-024 п.8) |
| Комиссия партнёра (ADR-013) | NOT_IMPLEMENTED в Beauty | HS `V43/V44`, `J/payments/domain/{Commission,CommissionRule}.java` | 0 по constraint | Beauty domain, копия чистых правил + общие тест-векторы (ADR-013: «Beauty adopts this contract in its own migrations») |
| Партнёрский ledger | NOT_IMPLEMENTED в Beauty | `docs/payments/PARTNER_LEDGER.md`, `SettlementLedger.java` | — | Только вместе с PSP. Не писать в HS-ledger |

## 6. Отзывы, избранное, маркетинг

| Возможность | Статус | Доказательства | Beauty сегодня | Рекомендация |
|---|---|---|---|---|
| Отзывы и рейтинги | READY базово / NEEDS_EXTENSION | B `V4`, `V11`; HS `J/reviews/**` (фото, жалобы, ответы, аналитика) | Отзыв + публикация Control; фото/жалоб/ответов не найдено в API | Beauty domain; расширять по референсам |
| Избранное | READY (раздельно) | B `consumer_favorite_salon` (V8); HS `user_favorite`, `user_favorite_master` | Салоны | Beauty domain; объединённый экран — на клиенте |
| Промо, рефералы, сегменты, кампании (ADR-014) | NOT_IMPLEMENTED для Beauty; фактически BLOCKED до извлечения | `HS J/marketing/**`, `mkt_*`; модуль читает HS partner/offer/booking/payment | Нет | ADR-014 п.2: при запуске второй вертикали модуль извлекается в свой сервис, Beauty интегрируется API/events. Не копировать `mkt_*` в Beauty. `DOMAIN_OWNERSHIP.md` #1021 пока оставляет `mkt_*` в `home_db` — согласовать |
| Баннеры/Home CMS | NEEDS_EXTENSION | HS `V14`, `V82`, `J/home/**` | — | Core-контент; сейчас привязан к HS-услугам |
| Feature flags (ADR-023) | REUSABLE (сервис + HTTP-контракт); не развёрнут | `services/feature-flags/api/openapi.yaml`; `B J/featureflags/**` | Гейт `beauty.partner_cabinet`, fail-closed | Core. HS `mkt_feature_flag` не переносить сейчас. Развёртывание нужно до кабинета на DEV (иначе 403, ADR-023) |

## 7. Медиа, аудит, аналитика, наблюдаемость, профиль

| Возможность | Статус | Доказательства | Beauty сегодня | Рекомендация |
|---|---|---|---|---|
| Фото в S3 (presigned, sniff) | REUSABLE только как шаблон; скопировано | `J/media/**` обоих сервисов | Копия; S3 по конфигу | Core: кандидат №1 на библиотеку `platform/*` |
| Аудит Control | READY в Beauty (свой) | B `V10` `control_audit_log`, `J/operators`; HS `V38` + `V63` | Отдельный журнал | Общий формат записи; объединённый просмотр — проекция в platform. Control UI читает два API |
| Кросс-доменный Control (BFF, фильтр домена, KPI) | NOT_IMPLEMENTED | В `apps/zangar_control` найдено упоминание Beauty только в мониторинге (`shell/monitoring.dart`) | Backend control API есть (`/control/{summary,partners,appointments,reviews,...}`) | Core shell + модуль домена; второй upstream BFF |
| Аналитика | NEEDS_EXTENSION | HS `J/analytics/**`; B `/control/summary` | Только summary | Сначала API каждого домена; `analytics_db` позже |
| Observability | REUSABLE (стек и пакет) | `infrastructure/observability/`, `packages/zangar_observability`, `/actuator/prometheus` в B; `HS J/operators/api/control/MonitoringController.java` включает job `beauty` | Метрики экспонируются; `services/beauty/monitoring/alerts.yml` только в #1021 | Core. Доставка метрик с DEV не проверена |
| Профиль клиента (имя/телефон), адреса, аватар | NEEDS_EXTENSION | HS `V8/V9/V79`, `/api/v1/me/profile`; в IMPLEMENTATION_PLAN открытое решение владельца | В записи нет имени/телефона клиента | Core (`platform_db`). Не копировать `user_profile` в Beauty; до решения — не показывать |
| Организация (одна компания в двух доменах) | NOT_IMPLEMENTED | `DATABASE_PER_DOMAIN.md`; раздельные `partner` | Две несвязанные строки | Core: `organization_id` без FK, связывание с подтверждением Control, не по названию |
| Переключатель пространств (Business/Pro) | REUSABLE (библиотека); подключён в Business | `packages/zangar_workspaces`, `apps/zangar_business/lib/app.dart:217`, `ZANGAR_BEAUTY_URL` | Business есть (не проверено на устройстве); Pro, Control нет | Core package |
| Identity в приложениях, дизайн, календарь, passkey, app lock | REUSABLE (библиотеки) | `packages/zangar_{identity,phone_signin,design,calendar,app_lock,device}` | — | Core packages |

## 8. Draft PR #1021: platform_db, routing, outbox/inbox

| Возможность | Статус | Доказательства (FETCH_HEAD) | Замечания |
|---|---|---|---|
| ADR-024, карта владения таблиц | принято как направление, не в main | `architecture/adr/024-*.md`, `architecture/database/table-ownership.yaml`, `docs/database/*` | `beauty_db` = 24 таблицы по документу PR |
| `platform_db` и physical shards | NOT_IMPLEMENTED | `CURRENT_STATUS.md`: «не существуют», ничего не развёрнуто | Платформенные глобальные таблицы остаются в HS |
| `platform/db-routing` | BLOCKED для подключения | там же: «К сервисам не подключён»; нет `city_id` в нужных таблицах (`CROSS_SHARD_TRANSACTIONS.md`) | Это platform-библиотека, не код другого сервиса; подключение потребует изменения сборки/Docker-контекста сервиса (вывод) |
| Outbox/inbox | NEEDS_EXTENSION | `OutboxRelay.java`, `IdempotentConsumer.java`; тесты есть (не запускал) | Нет планировщика relay, транспорта (`Publisher`), очистки, алертов. Существующие `notification_outbox` — только push, не доменные события |
| Партиционирование | в ветке | HS `V86`, Beauty `V13__partition_append_only_history.sql` | **Конфликт-зона:** следующая миграция Beauty — не V13 (на main последняя V12, V13 занят PR), HS — не V86. PR меняет `application.yml`, `runtime-grants.sql`, тестовую базу обоих сервисов. Следующий свободный ADR — 025 |

Расхождения документов для согласования: `DATABASE_PER_DOMAIN.md` (имя `zangar_platform`, перенос городов поэтапно) и ADR-024 (`platform_db`, туда же feature flags); `domain-boundaries.md` («Organizations: shared identifiers») и фактическое отсутствие. ADR-001/002 в файлах имеют статус `Proposed`.

## 9. Дублирование Beauty и Home Services

Метод: сравнение множеств непустых строк после замены имени пакета; это приблизительная мера. Формат: общих / строк в Beauty-файле.

| Что | Общих/строк B |
|---|---|
| `media/SigV4` | 115/130 |
| `media/S3PhotoStorage` | 137/154 |
| `media/PhotoStorage`, `PhotoStorageConfig`, `ImageSniffer` | 14/45, 24/52, 12/17 (пакет ImageSniffer различается) |
| `web/CorrelationIdFilter`, `ApiError`, `ApiException`, `GlobalExceptionHandler` | 39/43, 8/10, 14/18, 40/55 |
| `security/SecurityConfig`, `ProductionConfigGuard` | 98/117, 60/71 |
| `notifications/FcmProvider`, `PushWorker`, `DeviceRepository` | 76/118, 54/141, 28/62 |
| `operators/*` (Role, Permission, Guard, Directory, Admin, AuditLog) | 20/35, 3/6, 16/26, 28/47, 42/114, 11/24 |

Структурные дубли (не строки): таблицы `partner/partner_member/specialist/schedule/time_off`, invite-коды, `notification_device/preference/outbox`, `control_operator/control_audit_log`, review, direct payment.

Как убирать без нарушения правил «нет импорта кода между сервисами» и «нет универсального order/booking/catalog»:
1. **Допустимое дублирование** (доменное): партнёр, мастер, расписание, запись, отзыв, оплата. Оставить.
2. **Техническое** (web, security, media, FCM): отдельным ADR — версионируемые библиотеки в `platform/` (как `db-routing`), сервис фиксирует версию и выпускается независимо; до ADR — копии из `templates/spring-service` + contract-тесты. ADR-012 отверг общую push-библиотеку «пока не появится третий сервис» — не нарушать это без нового решения.
3. **Глобальные данные** (устройства, preferences, операторы, города, verticals, профиль, организация, удаление, блокировки): владелец — platform-сервис/`platform_db`; домены получают события/снимки и проверяют локально.

## 10. Предлагаемое разделение и порядок

- **Core:** Identity (и исправление `zangar-api-admin`), feature flags, города/verticals, профиль, организация, удаление аккаунта и блокировка клиента (события), поддержка, маркетинг после извлечения, объединённый аудит/аналитика, Flutter-пакеты.
- **Home Services:** свои заказы, сметы, споры, зоны, трекинг, платежи и ledger.
- **Beauty:** каталог, запись, ресурсы, роли внутри салона, отзывы, оплата, комиссия, realtime-события, чат и push своего домена.

До pilot (P0): (а) участие Beauty в удалении аккаунта — минимум fail-closed проверка «есть ли активные записи/роль в Beauty» через узкий API или событие, sweeper держать выключенным; (б) блокировка клиента — решение: событие `client.blocked` в проекцию Beauty (без синхронной зависимости на HS); (в) закрыть риск `zangar-api-admin`; (г) rate limit; (д) развернуть feature-flags и настроить bootstrap-оператора на DEV (`KC_*` уже заданы) (действия владельца/инфры); (е) регистрировать каждую новую зависимость в `service-registry.yaml`.
