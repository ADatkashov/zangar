# Производительность баз данных: home-services и beauty

Аудит от 2026-12-29, HEAD `f89f732`. Замеры сделаны на схеме **до** незакоммиченного партиционирования V86/V13 (другая задача): после него `booking_event` партиционирован, планы и способ создания индексов нужно перепроверить (на партиционированном родителе `CREATE INDEX CONCURRENTLY` недоступен).

## Статус исправлений High (этап 2, Home Services V88)

Разделы P1–P10 ниже описывают состояние на момент аудита.

| Находка | Статус |
|---|---|
| P1 | Исправлено: `idx_payment_intent_order`, `idx_booking_event_auto_decline` |
| P2 | Исправлено: `idx_booking_created`, `idx_booking_event_created`, сначала id страницы, `counts`/`summary` без коррелированных подзапросов |
| P3 | Не исправлено, см. ниже |

Замеры на партиционированной схеме: `postgres:17-alpine`, 200 000 заказов, 800 000 `booking_event`, 100 000 `payment_intent`, 70 000 отзывов. `EXPLAIN (ANALYZE)`, медиана 7 прогонов после прогревочного. Машина с 4 CPU и посторонней нагрузкой (load average около 9), поэтому абсолютные времена ненадёжны; сравнивать порядок величин.

| Запрос | До | После |
|---|---|---|
| список заказов клиента (20 строк) | 438 мс | 3.6 мс |
| история заказов Control (50 строк) | 1127 мс | 0.8 мс |
| список Control, стр. 1 | 258 мс | 22 мс |
| список Control, OFFSET 10 000 | 936 мс | 31 мс |
| `counts` списка Control | 401 мс | 119 мс |
| `summary` списка Control | 2416 мс | 270 мс |

`counts` и `summary` по-прежнему считают все заказы и растут линейно с их числом. Планы и использование индексов проверяет `PerformanceIndexesTest`.

### Миграция V88

`db/migration/V88__Performance_indexes.java`: индексы строятся `CONCURRENTLY`, запись не блокируется, предыдущая версия приложения работает. На `booking_event` индекс создаётся `ON ONLY` на родителе (короткий `SHARE`-лок, `lock_timeout = 10s`), затем на каждой партиции конкурентно и присоединяется; новые партиции получают его автоматически. На тестовом объёме применение заняло около 1 с.

- Нужен `spring.flyway.postgresql.transactional-lock: false` (задан в `application.yml`), иначе `CONCURRENTLY` бесконечно ждёт блокировку самого Flyway (воспроизведено). Это же касается любого другого запуска этих миграций.
- `CONCURRENTLY` ждёт завершения ранее начатых транзакций: долгая транзакция задерживает миграцию.
- Миграция выполняется вне транзакции. При сбое удалите неуспешную запись (`DELETE FROM flyway_schema_history WHERE version = '88' AND NOT success`) и запустите снова: невалидные индексы перестраиваются.
- Репетиция DR (`infrastructure/database-dr/drill.py`) применяет только SQL-миграции, поэтому индексов V88 в ней нет.

### P3 отложено

Одного изменения интервала мало: БД опрашивают и sweeper дедлайнов (30 с), и `PushWorker` (15 с), и `MarketingScheduler` (60 с). Чтобы compute засыпал, все паузы должны быть больше 5 минут, а это задерживает push, авто-отклонение и запуск кампаний. Эффект на DEV в аудите — предположение: сначала нужен фактический расход compute из консоли Neon и решение о допустимых задержках.

## Методика и ограничения

- Локальный `postgres:17-alpine`, лимит 1 ГБ, копия схемы, тёплый кэш (второй прогон). Это не Neon 0.25 CU: абсолютные времена там будут другими.
- home-services: 200 000 заказов, 800 000 `booking_event`, 100 000 `payment_intent`, 200 партнёров, 1 000 мастеров, 50 000 клиентов. «Тяжёлый» клиент — 2 000 заказов, «тяжёлый» партнёр — около 10 000.
- beauty: 200 000 записей, 600 000 событий, 100 салонов.
- Данные синтетические; таблицы чатов, смет и фото пустые. Нагрузка на мастера (около 1 000 заказов) завышена.
- Запросы — из кода, местами с сокращённым списком колонок.

## Находки по приоритету

### P1. High. `payment_intent` без индекса по `order_id`. Проверено (EXPLAIN)

Есть только частичный `payment_intent_active_order_uq` (`created|processing`). Подзапрос выполняет Seq Scan на каждую строку: `orders/infrastructure/OrdersRepository.java:86-87`, `booking/infrastructure/ControlQueries.java` (`orderHistory`).

```sql
CREATE INDEX CONCURRENTLY idx_payment_intent_order ON payment_intent (order_id, created_at DESC);
CREATE INDEX CONCURRENTLY idx_booking_event_auto_decline ON booking_event (booking_id) WHERE action = 'auto_decline';
```

Второй индекс убирает Seq Scan всей `booking_event` для флага `auto_declined` (`OrdersRepository.java:85`). Вместе:

| Запрос | До | После |
|---|---|---|
| список заказов клиента (20 строк) | 231 мс | 1.9 мс |
| история заказов Control (50 строк) | 284 мс | 0.5 мс |

### P2. High. Список заказов Control: сортировка без индекса и рейтинг мастера для всех строк. Проверено

`orders/infrastructure/ControlOrderListRepository.java:195-201` (`items`): `LEFT JOIN LATERAL` рейтинга считается до `OFFSET`, нет индекса под `ORDER BY created_at DESC, id`.

| Вариант | стр. 1 | OFFSET 10 000 |
|---|---|---|
| сейчас | 331 мс | 2277 мс |
| только индекс | 189 мс | 1826 мс |
| индекс + сначала id страницы, потом join | 229 мс | 241 мс |

```sql
CREATE INDEX CONCURRENTLY idx_booking_created ON booking_request (created_at DESC, id);
```

```sql
WITH page AS (SELECT b.id /* те же FROM/WHERE */ ORDER BY b.created_at DESC, b.id LIMIT :limit OFFSET :offset)
SELECT ... FROM page JOIN booking_request b USING (id) ... LEFT JOIN LATERAL (<rating>) rt ON true
ORDER BY b.created_at DESC, b.id;
```

Оставшиеся ~200 мс — агрегат рейтинга (Seq Scan `review` на каждую строку страницы). Дальше — хранимый агрегат рейтинга по мастеру.

Связанное (без исправления индексом): `counts` — 163 мс; `summary` с коррелированным `TODAY` (`ControlOrderListRepository.java:170-171`) — 1036 мс; sargable-вариант `e.created_at >= date_trunc('day', now() AT TIME ZONE 'Asia/Almaty') AT TIME ZONE 'Asia/Almaty'` дал 701 мс. Дашборд — около 170-200 мс, список клиентов — 161 мс: оба растут линейно с числом заказов.

### P3. High. Фоновые опросы не дают Neon засыпать. Арифметика проверена, эффект на DEV — предположение

`DecisionDeadlineSweeper` — каждые 30 с, `PushWorker` — каждые 15 с (если включён). Пока инстанс приложения не спит, база не простаивает 5 минут. 0.25 CU × 730 ч ≈ 182 CU-ч против [100 CU-ч на проект в Free](https://neon.com/docs/introduction/plans); после исчерпания compute приостанавливается до следующего месяца. На Render Free инстанс сам засыпает без трафика, что снижает риск. Проверить фактический расход в консоли Neon; варианты: увеличить интервалы при простое, планировать следующий запуск по ближайшему дедлайну.

### P4. Medium. Бюджет соединений меньше двойного инстанса. Конфигурация проверена, отказ не воспроизводился

- Пул `DB_POOL_SIZE=5` на инстанс (миграции: 1), `minimumIdle` не задан, значит равен 5.
- home-services дополнительно держит `LISTEN` через `DriverManager`, пока есть WebSocket-клиенты.
- Роль: `CONNECTION LIMIT 10` (`services/home-services/ops/bootstrap-role.sql:6-8`, `infrastructure/scripts/beauty-bootstrap-role.sql:6-8`).

При пересечении старого и нового инстанса во время деплоя: home 2 × (5+1) = 12 > 10. Серверный `max_connections` при 0.25 CU — [112](https://neon.com/docs/manage/computes), ограничивает именно роль.

Исправление: поднять лимит роли (`ALTER ROLE home_services_app CONNECTION LIMIT 15;`) или уменьшить потолок пула (`DB_POOL_SIZE=4`: 2 × (4+1) = 10, без запаса). `spring.datasource.hikari.minimum-idle: 1` — только смягчение: простаивающих соединений меньше, но под нагрузкой пул по-прежнему растёт до `maximumPoolSize`.

### P5. Medium. Один поток планировщика. Конфигурация проверена, задержки не замерялись

`spring.task.scheduling.pool.size` не задан (по умолчанию 1). `MarketingScheduler` отправляет push синхронно (`marketing/application/MarketingPushService.java:66-146`, до 200 получателей, на каждого несколько запросов и HTTP-вызовы FCM — это N+1) и может задержать авто-отклонение заказов и realtime-sweep.

```yaml
spring.task.scheduling.pool.size: 3
```

Для N+1: выбирать preferences, счётчики за 7 дней и устройства пачкой по всем получателям.

### P6. Medium. Списки без пагинации, фильтрация в Java. Проверено

- `booking/infrastructure/BookingRepository.java:140,155,237`: жёсткие `LIMIT 100/200` без курсора — старые строки молча пропадают. `proJobs` сортирует по `slot_start` по возрастанию, поэтому после 200 заказов новые не видны.
- `booking/application/business/PartnerBookingService.java:55-56`: каждый GET сначала выполняет `expireDue`, затем для STAFF фильтрует уже обрезанные 200 строк в Java.
- beauty: те же `LIMIT 200` (`ListLimits.MAX_ROWS`), `proAppointments` тоже по возрастанию.

Исправление: keyset-пагинация, фильтр STAFF в SQL, для pro — фильтр по активным статусам и дате.

Индекс под очередь партнёра (31 мс → 7.8 мс):

```sql
CREATE INDEX CONCURRENTLY idx_booking_partner_queue ON booking_request (partner_id, urgent DESC, slot_start, id);
```

### P7. Medium. Лента уведомлений растёт с объёмом `booking_event`. Проверено

`notifications/infrastructure/NotificationFeedRepository.java:17-44`.

| Запрос (home) | Время |
|---|---|
| items / unread клиента с 4 заказами | 0.2 / 0.1 мс |
| items / unread тяжёлого клиента | 43 / 35 мс (Seq Scan `booking_event`) |
| unread партнёра с курсором 0 | 72 мс |
| Control feed | 48 мс; с частичным индексом 0.07 мс |

```sql
CREATE INDEX CONCURRENTLY idx_booking_event_control ON booking_event (id DESC)
 WHERE action IN ('dispute_opened','problem_reported');
```

(Замерено при нуле подходящих событий.) Для partner/consumer на большем объёме — ограничить unread сверху (`count` по подзапросу с `LIMIT 100`).

### P8. Low. Beauty. Проверено

| Запрос | Время |
|---|---|
| список клиента / партнёра | 0.7 / 5 мс |
| страница Control | 38 мс; с индексом 0.05 мс |
| `count(*)` Control | 16 мс |
| feed тяжёлого клиента | 21 мс |
| unread тяжёлого партнёра | 52 мс |

```sql
CREATE INDEX CONCURRENTLY idx_appointment_start ON appointment_request (slot_start DESC, id);
```

Позиции записей грузятся пачкой (`IN (:ids)`), N+1 там нет.

### P9. Low. FK без поддерживающего индекса и дубли индексов. Проверено по каталогу

Индексы для FK добавлять там, где родителя удаляют или по колонке фильтруют; не все подряд.

home-services, приоритетные (частичные индексы, если они есть, FK-проверки покрывают не всегда): `booking_request.specialist_id` (есть частичный), `order_photo.booking_id` (есть частичный), `payment_intent.order_id` (P1), `payment_settlement(intent_id)`, `payment_settlement(partner_id)`, `payment_event.intent_id`, `mkt_promo_redemption.promo_id/order_id` (частичные), `partner_member.partner_id`, `specialist.partner_id`, `support_request.booking_id`. Всего без полного индекса 64 колонки/набора, в основном marketing и справочники.

beauty: `specialist.partner_id`, `service_offer.category_id`, `notification_outbox.appointment_id` (CASCADE), `appointment_item(service_id, partner_id)` (CASCADE), `appointment_request(service_id, partner_id)` и `(specialist_id, partner_id)`, `specialist_time_off(specialist_id, partner_id)`, `consumer_favorite_salon.partner_id` (CASCADE).

Дубли:

```sql
DROP INDEX CONCURRENTLY idx_booking_consumer;          -- префикс idx_booking_consumer_created
DROP INDEX CONCURRENTLY idx_estimate_line_estimate;    -- дублирует unique (estimate_id, position)
DROP INDEX CONCURRENTLY idx_offer_city;                -- покрыт idx_service_offer_city_new (оба WHERE active)
DROP INDEX CONCURRENTLY idx_review_appointment;        -- beauty, дублирует review_appointment_id_key
```

Миграциям с `CONCURRENTLY` нужен `executeInTransaction=false` во Flyway.

### P10. Low. Offset-пагинация и sweeper-запросы

- `OFFSET` на растущих таблицах: списки Control (заказы, споры `ControlDisputeRepository`, поддержка, маркетинг, аудит), beauty `ControlAppointmentRepository.java:38`, `ReviewRepository.java:95`, каталог. Для заказов и аудита перейти на keyset.
- Дедлайн-sweeper: 0.04 мс, частичный индекс есть, порция 100. Claim push-outbox использует `SKIP LOCKED` и частичный индекс по `due_at`.
- Очистка `notification_outbox`, `notification_seen`, `mkt_event` в коде не найдена: задать retention.
- Экспорты ограничены (`ControlDisputeService` 20 000 строк, отчёты `limit+1`).

## Порядок внедрения

1. P1 (два индекса).
2. P4 и P5 (конфигурация).
3. P2 (индекс и переписанный запрос), P7 (Control), P8.
4. P6 (контракт пагинации), дубли и FK.
