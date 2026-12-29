# Beauty: дизайн базы данных

Основание: `services/beauty` на `main` `7ebecaf` (Flyway V1-V12) и открытый draft PR #1021 (`claude/zealous-davinci-dkx1ic`, V13, ADR-024). Миграции лежат в `services/beauty/src/main/resources/db/migration`.

## 1. Текущая схема (main)

Отдельная БД `zangar_beauty`, расширение `btree_gist`. Runtime-роль миграции не выполняет (отдельный профиль `migrate`), права выдаются явно: `ops/runtime-grants.sql`, проверка `ops/check-runtime-grants.sql`.

**Критично:** на `main` нет `USAGE` на `appointment_event_id_seq`; под `beauty_app` записать событие (а значит и запись) нельзя. Воспроизведено на PostgreSQL 16; исправление есть в PR #1021.

### Салон, персонал, каталог

| Таблица (миграция) | Ключевые колонки | Ограничения и индексы |
|---|---|---|
| `service_metadata` (V1) | `id`, `created_at` | служебная |
| `partner` (V2, V6, V11) | `id`, `name`, `city` (slug), `address_text`, `latitude/longitude numeric(9,6)`, `timezone` (по умолчанию `Asia/Almaty`), `active`, `logo_key`, `suspended_at`, `suspension_reason` | координаты только парой; `idx_partner_city_active`, `idx_partner_city_name`. Один `partner` = одна точка |
| `partner_member` (V2) | `subject` PK, `partner_id` | один аккаунт - один салон; роли внутри салона нет |
| `specialist` (V2, V6, V11) | `id`, `partner_id`, `subject` UNIQUE, `name`, `active`, `available`, `verified`, `restricted`, `photo_key` | `UNIQUE(id, partner_id)`; `verified` ни одним кодом не выставляется |
| `service_category` (V2) | `code` UNIQUE, `title_ru/kk/en`, `sort_order`, `active` | 8 категорий засеяны миграцией |
| `partner_schedule` (V2) | PK `(partner_id, weekday 1..7)`, `start_time`, `end_time` | `end > start`: один интервал в день, без перерывов, ночных смен и праздников; расписание только салона |
| `service_offer` (V2, V11) | `partner_id`, `category_id`, `city` (копия из салона), названия/описания ru/kk/en, `price_type fixed/from`, `price_from_tenge`, `currency KZT`, `duration_minutes 5..480`, `buffer_minutes 0..60`, `active`, `suspended_at` | `UNIQUE(id, partner_id)`; `idx_service_offer_catalog` (partial, `active`), `idx_service_offer_partner`. Это и есть прайс-лист |
| `service_offer_image` (V6) | `offer_id`, `image_key`, `revision`, `sort_order`, `available` | `UNIQUE(offer_id, revision)` |
| `consumer_favorite_salon` (V8) | PK `(consumer_subject, partner_id)` | |
| `specialist_invite`, `specialist_account_event`, `specialist_invite_failure` (V9) | хэш кода, срок, accepted/revoked; журнал; неудачные попытки | `uq_specialist_invite_open` (partial unique) |
| `pro_role_grant` (V12) | `subject` PK, `specialist_id`, `status pending/granted/cancelled`, `attempts`, `next_attempt_at` | очередь выдачи роли `pro` |

### Запись

| Таблица | Ключевые колонки | Ограничения |
|---|---|---|
| `appointment_request` (V3, V8) | `appointment_number` (sequence с 100001), `service_id`, `partner_id`, `specialist_id` NULL = «любой мастер», `consumer_subject`, снимки названий/салона/`city`/цены, `duration_minutes`, `buffer_minutes`, `slot_start`, `slot_end` (с буфером), `status`, `version`, `idempotency_key`, `request_fingerprint`, `cancelled_by_role`, `consumer_cancel_reason` | статусы pending, confirmed, declined, assigned, accepted, in_progress, completed, cancelled, no_show; составные FK на услугу и мастера в пределах салона; `uq_appointment_idempotency(consumer_subject, idempotency_key)`; `idx_appointment_city_start` (V11) |
| `appointment_item` (V8) | PK `(appointment_id, position 0..9)`, `service_id`, снимки цены/длительности/буфера | `UNIQUE(appointment_id, service_id)`; мастера и времени на позицию нет |
| `appointment_event` (V3) | `bigserial id`, actor, action, from/to, `detail` | append-only по правам |
| `specialist_time_off` (V3) | `specialist_id`, `partner_id`, `starts_at`, `ends_at`, `reason` | `idx(specialist_id, starts_at, id)`; индекса по `partner_id` нет |
| `completion_confirmation`, `review` (V4) | подтверждение клиентом; `rating 1..5`, `punctual/quality/tidy`, `comment`, `published` | один отзыв на визит |

### Оплата, уведомления, Control

| Таблица | Суть |
|---|---|
| `appointment_payment` (V8) | PK `appointment_id`; `method cash/transfer/partner_qr`; `status created/processing/succeeded/disputed`; `commission_tenge CHECK = 0`; trigger: `succeeded` финален, сумма неизменна |
| `appointment_payment_event` (V8) | журнал оплат; UPDATE запрещен триггером, DELETE - отсутствием права |
| `user_notification_state` (V5) | PK только `subject` (общий маркер прочтения для всех приложений, см. дефекты) |
| `notification_device`, `notification_preference`, `notification_outbox` (V7) | FCM android; `UNIQUE(app, installation_id)`, `token` UNIQUE; outbox `UNIQUE(device_id, event_key)`; trigger `push_appointment` на `appointment_event` |
| `control_operator`, `control_audit_log` (V10) | операторы по ADR-016; журнал неизменяем (triggers на UPDATE/DELETE/TRUNCATE) |

## 2. Конкурентность и защита от двойной записи

1. Exclusion constraint `ex_specialist_live_interval` (`V3__appointments.sql:44-46`): у одного мастера не пересекаются интервалы `[slot_start, slot_end)` в статусах pending, confirmed, assigned, accepted, in_progress.
2. `ex_consumer_live_interval` (`V3:50-52`): то же для клиента.
3. Advisory lock салона `pg_advisory_xact_lock(hashtextextended('beauty.salon.<partnerId>',0))` (`appointment/infrastructure/SlotRepository.java:87`): сериализует создание, перенос, confirm/assign, moderation.
4. Емкость с учетом «любого мастера» считается в коде: backtracking `appointment/domain/Occupancy.java:16` (`SEARCH_LIMIT = 20000`, при превышении слот считается занятым). БД это правило не гарантирует: оно держится только на advisory lock.
5. Идемпотентность создания: `Idempotency-Key` + fingerprint (`appointment/application/ClientAppointmentService.java:47-85`).
6. Optimistic `version` в guarded UPDATE; `expectedVersion` в API необязателен.

Проверено тестами (`CapacityApiTest`, `VersionAndConflictApiTest`): 8 параллельных записей на 2 мастеров дают ровно 2 успеха; параллельные переносы не создают овербукинг.

## 3. Гео, город, шардирование

- Город есть только как текстовый slug: `partner.city`, `service_offer.city` (копия), `appointment_request.city` (снимок). Таблицы городов и `city_id` реестра нет. Остальные таблицы (items, events, payments, reviews, time off, outbox) city-ключа не имеют.
- Гео-поиск есть: `GET /api/v1/public/salons` фильтрует по `city`, сортирует по расстоянию (haversine в SQL, `salon/infrastructure/SalonRepository.java:42`). PostGIS и пространственного индекса нет, радиуса/bbox нет.
- PR #1021 / V13: помесячный RANGE(created_at) для `appointment_event` и `control_audit_log` (старая таблица присоединяется как `_history`, есть `_default`), функции `partition_ensure_months` / `partition_status` (SECURITY DEFINER), grants, метрики, `PartitionMaintenance`. Таблицы с exclusion constraints не партиционируются (ADR-024 п.6). City-ключ V13 **не добавляет**.
- `architecture/database/table-ownership.yaml` (PR #1021): почти все таблицы Beauty помечены `shard-local` / `add-city-key`; `partner` и `partner_member` - `split`; `notification_device/preference`, `control_operator` - `move-to-platform`; `service_category` - `reference-replicated`.
- ADR-024 п.7: календарь имеет один шард-владелец; мастер, работающий в нескольких городах, резервируется там.
- V13 берет `ACCESS EXCLUSIVE` на две таблицы; `lock_timeout 10s`.

## 4. Целевые расширения

Правила: новые миграции только после V13 (фактические номера назначаются при реализации, после синхронизации с `main`); expand-contract; без cross-database FK (на platform/marketing - только идентификаторы и снимки); для каждой таблицы обновлять `runtime-grants.sql`, `check-runtime-grants.sql`, `table-ownership.yaml`; новые city-bound таблицы сразу получают `city_id`.

Порядок (M1 раньше M2 и т.д.; буквы не являются номерами версий):

| Порядок | Изменение | Таблицы / колонки | Примечания |
|---|---|---|---|
| M1 | City key | `city_id` (nullable) в `partner` и shard-local таблицах; backfill по slug; NOT NULL отдельным contract-релизом | зависит от реестра городов ADR-024; согласовать с владельцем PR #1021, не дублировать |
| M2 | Сети и филиалы | `organization(id, name, …)`; `partner.organization_id`; `organization_member(subject, organization_id, partner_id NULL, role OWNER/MANAGER/STAFF/VIEWER)` по ADR-015 | `partner` остается филиалом (id и FK не меняются); `partner_member` живет до переключения чтения. Организация с филиалами в нескольких городах - global, при шардировании это reference/platform |
| M3 | График мастера | `specialist_shift(specialist_id, partner_id, weekday, start_time, end_time)` (несколько интервалов = перерывы); `schedule_exception(partner_id, specialist_id NULL, date, start_time NULL, end_time NULL, kind)` | пусто = действует расписание салона. `partner_schedule` не менять, пока старые клиенты пишут один интервал |
| M4 | Услуги мастера | `specialist_service(specialist_id, service_id, partner_id, price_tenge NULL, duration_minutes NULL, active)` | пусто у услуги = выполняют все (совместимость). Составные FK как в V3 |
| M5 | Slot hold | `slot_hold(id, partner_id, specialist_id NULL, consumer_subject, slot_start, slot_end, expires_at, idempotency_key, city_id)` | учитывается в `Occupancy` под тем же salon lock; exclusion constraint не может использовать `now()`, поэтому просроченные hold удаляются при чтении под lock и worker-ом. Для конкретного мастера гарантия только прикладная - покрыть concurrency-тестом |
| M6 | Сегменты визита (разные мастера/этапы) | `appointment_segment(id, appointment_id, position, specialist_id, starts_at, ends_at, live bool)` с `EXCLUDE (specialist_id, tstzrange) WHERE live` | dual-write, backfill из `appointment_request`, затем перенос гарантии; старый constraint снимать последним. Мульти-услуга у одного мастера уже работает без этого |
| M7 | Кабинеты и оборудование | `resource(id, partner_id, kind room/chair/device, name, active)`; `service_resource(service_id, kind, quantity)`; `appointment_resource(appointment_id, resource_id, starts_at, ends_at, live)` с exclusion | зависит от M6; слот доступен, если свободны и мастер, и ресурс |
| M8 | Дополнения | `service_addon(id, partner_id, service_id, title_*, price_tenge, duration_minutes, active)`; `appointment_addon` (снимок) | длительность входит в `slot_end` |
| M9 | Группы прайса | `service_group(partner_id, title_*, sort_order)`; `service_offer.group_id`, `sort_order` | сам прайс-лист уже есть |
| M10 | Портфолио | `specialist_portfolio_item(id, specialist_id, partner_id, image_key, caption, service_id NULL, status pending/published/rejected, consent_at)` | фото клиента требует согласия; модерация Control |
| M11 | Политика отмены и no-show | `booking_policy(partner_id, min_lead_minutes, cancel_window_minutes, pending_ttl_minutes, max_active_per_consumer)`; статус `expired` (расширение CHECK) | значения - решение владельца (открыто в `docs/production/beauty/IMPLEMENTATION_PLAN.md`). Новый статус выпускать после поддержки его клиентами |
| M12 | Итоговая сумма визита | `appointment_amendment(id, appointment_id, amount_delta_tenge, reason, state proposed/accepted/rejected)`; `appointment_payment.amount_tenge` берется из согласованной суммы | нужно для `price_type = from`; ADR-013 требует «agreed price A including approved additions» |
| M13 | Повторная запись | `appointment_request.source_appointment_id` NULL | отдельная таблица не нужна |
| M14 | Напоминания | `reminder_rule(partner_id NULL, offset_minutes, audience)`; offset в `event_key` | сейчас фиксированный 1 час в `PushWorker` |
| M15 | CRM клиентов салона | `salon_client(partner_id, consumer_subject, display_name, phone NULL, consent_version, consent_at, note, tags)` | персональные данные: нужны согласие, срок хранения и удаление по запросу аккаунта. Заметки о здоровье не хранить без отдельного решения |
| M16 | Акции и скидки | `appointment_discount(appointment_id, source salon/platform, external_reservation_id, code, amount_tenge)` | ADR-014: маркетинг сейчас внутри Home Services, Beauty интегрируется только API/событиями; `mkt_*` из Beauty не читать. Собственные скидки салона - `salon_promotion` |
| M17 | Лояльность | `loyalty_account`, `loyalty_entry` (append-only) | BLOCKED: нет правил программы |
| M18 | Комиссия и финансы | при online-оплате: `commission_policy`, поля frozen rule/bps на payment intent, `partner_ledger_entry` по ADR-013 | сейчас ADR-019: direct, комиссия 0 (CHECK в V8). Не смешивать режимы, `mode` хранить на платеже |
| M19 | Расходы на чтение финансов | индексы `appointment_payment(status, confirmed_at)` уже есть частично; отчеты салона - агрегаты по `appointment_request` + payment | материализованные витрины - только по замерам |
| M20 | Чат | `appointment_chat_message`, `appointment_chat_receipt` по образцу ADR-022 (своя БД) | realtime-канала в Beauty нет; `seq` назначается под lock записи |
| M21 | Жалобы и споры | `dispute(id, appointment_id, opened_by, kind, status, resolution, version)`, `dispute_message` | сейчас только `appointment_payment.status = disputed` без разрешения |
| M22 | Удаление аккаунта | анонимизация `consumer_subject`, `consumer_cancel_reason`, `review.comment` по событию платформы | сейчас механизма нет; exclusion и idempotency завязаны на subject |

### Технические долги схемы (делать вместе с ближайшей миграцией)

- Индекс `specialist_time_off(partner_id, starts_at)` (чтения по салону в `OccupancyRepository`).
- `user_notification_state`: ключ `(subject, app)`, expand: новая таблица или колонка, backfill, переключение.
- Индекс `idx_review_appointment` дублирует unique (не критично).
