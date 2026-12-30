# Database Platform: фактическое состояние

Обновлено 2026-12-29. План: [DATABASE_MASTER_PLAN.md](DATABASE_MASTER_PLAN.md). Идёт этап 1.

| Часть этапа 1 | Состояние |
|---|---|
| Решение и целевая структура (ADR-024) | Готово |
| Инвентаризация 144 таблиц, ERD, владельцы | Готово |
| Аудит безопасности и производительности | Выполнен; отчёт по производительности в репозитории, отчёт по безопасности в публичный репозиторий не включён |
| Партиционирование и обслуживание партиций | В ветке: Home Services V86, Beauty V13; локально 515 и 135 тестов без ошибок. Не развёрнуто |
| Реестр, маршрутизатор, оркестратор Flyway, перенос города | В ветке: `platform/db-routing`, 30 тестов на пяти PostgreSQL 17. К сервисам не подключён |
| Репетиция backup и restore | В ветке: `infrastructure/database-dr`, локально прошла на синтетических данных. Neon, объектное хранилище и `platform_db` не проверены |

Этап 3 (`city_id`): миграции Home Services V89 и Beauty V15 проверены обновлением заполненной базы V86/V13 на
PostgreSQL 17 (`CityKeyMigrationTest`). Не развёрнуто; отчёт по данным DEV не выполнялся. Подробности:
[DOMAIN_OWNERSHIP.md](DOMAIN_OWNERSHIP.md), раздел «Ключ города».

Этап 4 (FK через границы): Home Services V90 и Beauty V23 проверены обновлением заполненных баз V89/V22 на
PostgreSQL 17 (`CrossBoundaryMigrationTest`), включая восстановление ограничений. Не развёрнуто. Подробности:
[CROSS_SHARD_TRANSACTIONS.md](CROSS_SHARD_TRANSACTIONS.md).

Этап 5, первая часть (реестр шардов и его владелец `services/feature-flags`, `SHARD_REGISTRY.md`): в ветке, проверено на
локальных PostgreSQL (28 тестов сервиса, 44 библиотеки, DR-репетиция). Данных в реестре нет, глобальные сущности не
перенесены, сервисы к маршрутизатору не подключены.

Этап 6 (маршрутизатор в Home Services и Beauty, один шард на домен, по умолчанию выключен): локально, проверено на
независимых PostgreSQL 17 (`RoutingEnabledTest` в обоих сервисах, `DomainRoutingTest` в библиотеке). Нигде не включён.
Подробности: [SHARD_ROUTING.md](SHARD_ROUTING.md).

Этап 7 (перенос города на второй шард и обратно): локально, миграции Home Services V96 и Beauty V24, проверено на
независимых PostgreSQL 17 (`CityMoveTest` в обоих сервисах). Не развёрнуто. Подробности:
[CITY_MOVE_RUNBOOK.md](CITY_MOVE_RUNBOOK.md).

Маршрутизация запросов между шардами: только Beauty, локально, два независимых PostgreSQL 17, перенос и возврат
через HTTP API (`ShardRoutingApiTest`). Home Services — ниже. Подробности: [SHARD_ROUTING.md](SHARD_ROUTING.md).

Home Services на двух шардах (V97): локально, только владение данными и копии (`ReadCopyTest`, два инстанса на двух
PostgreSQL 17).

Маршрутизация Home Services одним инстансом (V98): локально, `ShardedApiTest` и
`ShardedJobsTest` на двух PostgreSQL 17. Боевой перенос не разрешён без решения владельца.

Ничего из перечисленного не развёрнуто. Физических шардов и `platform_db` не существует.
