# Партиционирование (Home Services V86, Beauty V13)

Нативный `RANGE (created_at)` PostgreSQL, одна партиция на календарный месяц UTC. Это не шардирование: всё остаётся в одной базе сервиса.

`architecture/standards/database-standard.md` требует для партиционирования данных о нагрузке. Таких измерений пока нет: это упреждающее решение по требованию Database Platform, и выбраны только растущие append-only таблицы.

## Что партиционировано

| Сервис | Таблица | Почему |
|---|---|---|
| Home Services | `booking_event` | append-only история заказов |
| Home Services | `control_audit_log` | неизменяемый аудит, на него нет ссылок |
| Home Services | `mkt_campaign_event` | история, на неё нет ссылок |
| Home Services | `realtime_event` | транспорт, чистится по возрасту |
| Beauty | `appointment_event` | append-only история записей |
| Beauty | `control_audit_log` | неизменяемый аудит |

Не партиционированы:

- `payment_event`, `mkt_event`: глобальные уникальные ключи идемпотентности; ключ партиционированной таблицы обязан включать `created_at`, что ослабило бы их.
- `offer_view_daily`: маленький дневной агрегат (одна строка на услугу и день), обновляется upsert по `(offer_id, day)`.
- Beauty: календарь и резервации (exclusion constraints, защита от двойной записи); `appointment_payment_event`, `specialist_account_event`, `specialist_invite_failure` имеют малый объём.

## Раскладка

- `<таблица>_history`: прежняя таблица, присоединённая без копирования строк, диапазон `MINVALUE` до начала следующего после миграции месяца.
- `<таблица>_yYYYYmMM`: месяцы вперёд.
- `<таблица>_default`: страховка, в норме пуста.

## Что изменилось в схеме

- Первичный ключ стал `(id, created_at)`. `id` по-прежнему выдаёт та же последовательность, но уникальность одного `id` базой больше не гарантируется: не вставляйте `id` вручную.
- FK `notification_seen.event_id → booking_event(id)` заменён триггерами с тем же SQLSTATE `23503` и тем же именем ограничения (вставка, удаление, смена `id`, `TRUNCATE`).
- Триггерным функциям `enqueue_home_push` и `realtime_on_change` имя таблицы передаётся аргументом: иначе `TG_TABLE_NAME` был бы именем партиции.
- Права runtime-роли выданы только на родительские таблицы; прямого доступа к партициям нет. Миграция переносит права, поэтому предыдущая версия приложения работает с новой схемой.

## Миграция и блокировки

Миграция выполняется одной транзакцией и берёт `ACCESS EXCLUSIVE` на преобразуемые таблицы (в Home Services ещё на `notification_seen`), а также `SHARE ROW EXCLUSIVE` на родителей FK. Под блокировкой строится индекс `(id, created_at)` и сканируется каждая таблица, то есть время растёт линейно с объёмом; запись в эти таблицы ждёт. `lock_timeout = 10s` прерывает миграцию вместо очереди за долгой транзакцией: повторите запуск. На большом объёме сначала замерьте время на копии базы.

После миграции запустите обычный шаг `runtime-grants.sql`: до него приложение не может создавать партиции (растёт счётчик ошибок), остальное работает.

Откат приложения безопасен. Обратного преобразования схемы нет: восстановление из backup или новая forward-миграция.

## Обслуживание

Миграция создаёт 3 месяца вперёд. Дальше `PartitionMaintenance` (через 15 секунд после старта и раз в час) вызывает `SECURITY DEFINER` функции:

- `partition_ensure_months(table, months)`: только таблицы из allowlist, только добавляет будущие месяцы, идемпотентна, под advisory lock, `lock_timeout = 5s`.
- `partition_status()`: покрытие и число строк в default.

| Переменная | По умолчанию | Значение |
|---|---|---|
| `ZANGAR_PARTITIONS_MONTHS_AHEAD` | 3 | горизонт, 1–36 |
| `ZANGAR_PARTITIONS_INTERVAL` | `PT1H` | период проверки |
| `ZANGAR_PARTITIONS_REALTIME_RETENTION_MONTHS` | 0 (выключено) | только Home Services: сколько месяцев партиций `realtime_event` хранить |

Retention по умолчанию выключен. Аудит и бизнес-история автоматически не удаляются и не отсоединяются. Прежняя очистка `realtime_event` по возрасту строк не изменена; опустевшие месячные партиции остаются, пока retention не включён.

Метрики: `zangar_partitions_months_ahead`, `zangar_partitions_default_rows`, `zangar_partitions_failures_total`. Правила алертов: `services/<service>/monitoring/alerts.yml` (пока не загружены: scraper не развёрнут).

## Производительность

Отсечение партиций работает только при условии по `created_at`. Запросы по `booking_id`, `appointment_id` или `id` проверяют индекс каждой партиции, поэтому их стоимость растёт с числом месяцев. Следить за этим по мере накопления (первый кандидат на доработку: добавить нижнюю границу `created_at` по дате заказа).

## Runbook: строки в default

Если в `_default` есть строки месяца, функция не может создать его партицию и пропускает его (остальные создаются). Выполнять от роли миграций, `booking_event` заменить на нужную таблицу, горизонт должен покрывать самую позднюю строку. Триггеры на время переноса отключаются, чтобы не отправить push и realtime-сигналы повторно.

```sql
-- runbook
BEGIN;
SET LOCAL lock_timeout = '10s';
ALTER TABLE booking_event DETACH PARTITION booking_event_default;
SELECT partition_ensure_months('booking_event', 12);
-- Функция создаёт только текущий и будущие месяцы; прошедшие месяцы из default создаются здесь.
DO $$
DECLARE m timestamp;
BEGIN
    FOR m IN SELECT DISTINCT date_trunc('month', created_at AT TIME ZONE 'UTC') FROM booking_event_default
             WHERE created_at < date_trunc('month', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC' LOOP
        EXECUTE format('CREATE TABLE %I PARTITION OF booking_event FOR VALUES FROM (%L) TO (%L)',
                       'booking_event_y' || to_char(m, 'YYYY"m"MM'), m AT TIME ZONE 'UTC',
                       (m + interval '1 month') AT TIME ZONE 'UTC');
    END LOOP;
END $$;
ALTER TABLE booking_event DISABLE TRIGGER USER;
INSERT INTO booking_event SELECT * FROM booking_event_default;
ALTER TABLE booking_event ENABLE TRIGGER USER;
DELETE FROM booking_event_default;
ALTER TABLE booking_event ATTACH PARTITION booking_event_default DEFAULT;
COMMIT;
```

Runbook проверяется тестом `PartitioningTest` Home Services.
