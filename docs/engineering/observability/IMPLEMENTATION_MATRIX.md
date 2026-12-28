# Состояние интеграции
|Область|Статус|Доказательство и границы|
|---|---|---|
|Spring|IMPLEMENTED|RBAC, гистограммы, booking и outbox. На 1a46b60 прошли home-services, beauty и BFF. После слияния с чатом нужен повтор|
|Control|IN_PROGRESS|b67022e. AUDIT_READ, API, экран с источниками, p95, alerts, realtime, outbox, сбоями и суточным scrape. Не хватает детализации, SLO, design review|
|Flutter|IN_PROGRESS|78a4619 и a51247d. Общий пакет и точки входа. Сбор выключен, добавлен переключатель за флагом, нет проверки dSYM и устройств|
|Realtime|IN_PROGRESS|ADR-021, панель 08. Добавлены клиентские события fallback, проверка heartbeat впереди|
|PromQL|TESTED|56 выражений promtool, проверка переходов TargetDown и RealtimeDrop. Нет сверки значений с сервисами|
|OTLP|IN_PROGRESS|Actions 52142478005 подтвердил доставку синтетических trace и log, корреляцию и фильтрацию в Tempo и Loki. Приложения и агент ещё не проверены сквозным тестом|
|DR synthetic|TESTED|Postgres 17 Alpine, три базы, локально и run 52140820798|
|Grafana smoke|TESTED|Actions 52141386670, загрузка 16 панелей, отказ anonymous, запрос через Prometheus datasource, HTTPS окружения не проверены|
|Load harness|TESTED|Node smoke и loopback API с временным издателем и PostgreSQL. См. LOAD_TEST_RESULTS.md|
|Испытания сервисов|IN_PROGRESS|Проверен Home на синтетических данных. Есть таймауты и HTTP 500. Высокая нагрузка приостановлена после насыщения|
|CI и аудит|IN_PROGRESS|FINAL_AUDIT.md. На 1a46b60 Android и эмуляторы 4/4, iOS 1/4. Три задания не получили runner. Нет решения о merge|

Переходы DEV_VERIFIED, DEVICE_VERIFIED и PRODUCTION_READY требуют доказательств соответствующей среды. Следующие проверки по порядку — CI, согласие и privacy, приватный стенд с реальными метриками, restore и нагрузка, устройства, повторный аудит.

216ff5a — объединение запросов TESTED локальными тестами и сеансом нагрузки. Изменение 503 IMPLEMENTED после испытаний. Повторные испытания записи и перезапуска BLOCKED для вывода о готовности из-за таймаутов. Отчёт и агрегаты сохранены в LOAD_TEST_RESULTS.md и results/.

После fcd1e5c — ограничение JDBC IMPLEMENTED, освобождение ключа после QueryTimeoutException и безопасные ответы Home TESTED (5 локальных тестов). Повторное ревью и CI последнего SHA обязательны.

b686bfb — JDBC cancellation TESTED на одноразовой PostgreSQL 17, см. FINAL_AUDIT.md. d343e17 — Beauty workspace и обновлённый контракт IN_PROGRESS до результатов CI. Для PR задания iOS запрашивают одновременно до двух runners, все четыре приложения по-прежнему входят в матрицу.
