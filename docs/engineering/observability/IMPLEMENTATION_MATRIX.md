# Состояние интеграции
|Область|Статус|Доказательство и границы|
|---|---|---|
|Spring|IMPLEMENTED|64882b1. RBAC, гистограммы, booking и outbox. CI на предыдущем head, добавлены позитивные тесты, требуется повтор|
|Control|IN_PROGRESS|b67022e. AUDIT_READ, API, экран с источниками, p95, alerts, realtime, outbox, сбоями и суточным scrape. Не хватает детализации, SLO, design review|
|Flutter|IN_PROGRESS|78a4619 и a51247d. Общий пакет и точки входа. Сбор выключен, добавлен переключатель за флагом, нет проверки dSYM и устройств|
|Realtime|IN_PROGRESS|ADR-021, панель 08. Добавлены клиентские события fallback, проверка heartbeat впереди|
|PromQL|TESTED|56 выражений promtool, проверка переходов TargetDown и RealtimeDrop. Нет сверки значений с сервисами|
|OTLP|IN_PROGRESS|d3e7498. Collector validate, запуск отдельных компонентов. Нет подтверждения end-to-end|
|DR synthetic|TESTED|Postgres 17 Alpine, три базы, локально и run 52140820798|
|Grafana smoke|TESTED|Actions 52141386670, загрузка 16 панелей, отказ anonymous, запрос через Prometheus datasource, HTTPS окружения не проверены|
|Load harness|TESTED|LOAD_TEST_RESULTS.md, только локальная заглушка|
|Испытания сервисов|NOT_STARTED|Нет наполненного изолированного стенда|
|CI и аудит|IN_PROGRESS|FINAL_AUDIT.md. Нет решения о merge|

Переходы DEV_VERIFIED, DEVICE_VERIFIED и PRODUCTION_READY требуют доказательств соответствующей среды. Следующие проверки по порядку — CI, согласие и privacy, приватный стенд с реальными метриками, restore и нагрузка, устройства, повторный аудит.
