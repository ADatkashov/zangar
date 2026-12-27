# Состояние интеграции
|Область|Статус|Доказательство и границы|
|---|---|---|
|Spring|IMPLEMENTED|64882b1. RBAC, гистограммы, booking и outbox. Gradle не запускался успешно|
|Control|IN_PROGRESS|b67022e. AUDIT_READ, API, экран с источниками, p95, alerts, realtime, outbox, сбоями и суточным scrape. Не хватает детализации, SLO, design review|
|Flutter|IN_PROGRESS|78a4619 и a51247d. Общий пакет и точки входа. Сбор выключен, добавлен переключатель за флагом, нет проверки dSYM и устройств|
|Realtime|IN_PROGRESS|ADR-021, панель 08. Нет клиентской статистики fallback и heartbeat|
|PromQL|TESTED|52 выражения promtool, проверка переходов TargetDown. Нет сверки значений с сервисами|
|OTLP|IN_PROGRESS|d3e7498. Collector validate, запуск отдельных компонентов. Нет подтверждения end-to-end|
|DR synthetic|TESTED|Postgres 17 Alpine, три базы, локально и run 52140820798|
|Grafana|IN_PROGRESS|Docker VFS исчерпал диск, в CI reset при запуске, добавлен повтор GET|
|Load harness|TESTED|LOAD_TEST_RESULTS.md, только локальная заглушка|
|Испытания сервисов|NOT_STARTED|Нет наполненного изолированного стенда|
|CI и аудит|IN_PROGRESS|FINAL_AUDIT.md. Нет решения о merge|

Переходы DEV_VERIFIED, DEVICE_VERIFIED и PRODUCTION_READY требуют доказательств соответствующей среды. Следующие проверки по порядку — CI, согласие и privacy, приватный стенд с реальными метриками, restore и нагрузка, устройства, повторный аудит.
