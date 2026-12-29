# Beauty: аудит текущего состояния

Срез: 2026-12-29, `main` `7ebecaf`. Основа: чтение кода, CI-запусков и публичных GET на DEV. Подробности и доказательства: [audit/BACKEND.md](audit/BACKEND.md), [audit/APPS.md](audit/APPS.md), [audit/PLATFORM.md](audit/PLATFORM.md), [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md).

## Главный вывод

**Beauty не подключается с нуля.** Домен уже заведён как отдельный backend внутри той же экосистемы. Задача - исправить дефекты, развернуть платформенные зависимости и достроить приложения.

| Слой | Что есть на `main` |
|---|---|
| Backend | `services/beauty`: модули partner, salon, catalog, appointment, payment, notifications, media, operators, oversight, featureflags; OpenAPI 0.8.0, 103 операции |
| БД | отдельная `zangar_beauty`, Flyway V1-V12; exclusion constraints против двойной записи |
| Business | кабинет салона `apps/zangar_business/lib/beauty/` и переключатель `packages/zangar_workspaces` |
| Client | только реестр направлений; Beauty отфильтрован (`openable = {home_services}`) |
| Pro, Control | кода Beauty нет (кроме мониторинга в Control) |
| Дизайн | `design/beauty/{client,business,pro,control}` (концепты; соответствие приложениям не проверялось) |
| DEV | `zangar-dev-beauty` на образе коммита `31b943b9`, миграции V1-V12, `KC_*` заданы, салонов 0 |
| CI/CD | свои workflows: test, image, DB, deploy, smoke, ops, identity env |

## Что проверено запуском

| Проверка | Результат |
|---|---|
| `./gradlew test` на копии `services/beauty` (зеркало Maven из-за 429) | 133 теста, 0 failures |
| Воспроизведение дефектов временными тестами и на PostgreSQL 16 | см. ниже |
| Публичные GET на DEV | health UP, 8 категорий, `total: 0` салонов |
| Check-runs `7ebecaf` | 22 success, 1 skipped |
| Flutter-тесты и сборки, устройства, вход на DEV, Keycloak-тест админ-клиента, нагрузка | **не проверялись** |

## Критичные находки

| № | Находка | Где | Проверка |
|---|---|---|---|
| F1 | Runtime-роль `beauty_app` не имеет `USAGE` на `appointment_event_id_seq`: создание записи и все переходы падают. Исправление есть только в draft PR #1021 | `ops/runtime-grants.sql` | воспроизведено локально; описание #1021 сообщает о подтверждении на DEV |
| F2 | Следующий deploy образа с `main` без feature-flags и `FEATURE_FLAGS_URL` закроет весь кабинет салона (403) | `featureflags/`, workflows не задают переменную | чтение |
| F3 | Списки записей салона и мастера: по возрастанию с `LIMIT 200`, новые записи пропадают | `AppointmentReadRepository.java:71,84` | воспроизведено (салон) |
| F4 | Будущий визит можно начать, завершить и получить на него отзыв | `AppointmentTransition.java` | воспроизведено |
| F5 | Расписание салона и доступность мастера меняются при активных записях | `BusinessScheduleService`, `BusinessSpecialistService` | воспроизведено |
| F6 | Удаление аккаунта в Home Services не видит записи и роли Beauty и отключает пользователя в общем Identity | `AccountDeletionRepository.java` | чтение; sweeper выключен по умолчанию |
| F7 | Блокировка клиента из Control не действует в Beauty | `ClientBlockInterceptor.java` (только HS) | чтение |
| F8 | `zangar-api-admin` в локальном тесте смог назначить роль `control` | `docs/production/beauty/PROGRESS.md` | не повторялось |
| F9 | Приглашение мастера некуда ввести: в приложениях нет UI, а Pro пускает только с ролью `pro`, которая выдаётся после принятия | `platform/identity/README.md`, apps | чтение |
| F10 | Control web BFF знает только Home Services; префиксы `/api/v1/control/**` двух сервисов совпадают | `ControlGateway.java` | чтение |
| F11 | `main` не защищён: API возвращает `protected: false`, rulesets пустые | GitHub API | проверено этой интеграцией |

Остальные дефекты (19 по backend, 15 по приложениям) перечислены в приложениях аудита.

## Ответы по областям анализа

| Область | Статус | Коротко |
|---|---|---|
| Архитектура четырёх приложений | NEEDS_EXTENSION | общие пакеты есть; Beauty только в Business |
| Backend-модули и REST API | NEEDS_EXTENSION | ядро записи есть; нет филиалов, графиков мастеров, финансов |
| Структура БД, Flyway | NEEDS_EXTENSION | V1-V12; следующие номера после V13 из #1021 |
| Geo-sharding, partitioning | NOT_IMPLEMENTED на `main` | ADR-024 и `platform/db-routing` в #1021, к сервисам не подключены; city key в записях - только текстовый slug |
| Keycloak, роли, права | NEEDS_EXTENSION | общий realm готов; нет ролей внутри салона и выдачи `business` |
| Каталог и категории | READY | свой каталог Beauty, 8 категорий |
| Онлайн-запись и расписание | NEEDS_EXTENSION | запись есть; график только салонный, дефекты F1, F4, F5 |
| Филиалы, сотрудники, специалисты | NEEDS_EXTENSION | мастера есть; сетей и ролей нет |
| Жизненный цикл записи | NEEDS_EXTENSION | статусы есть; нет TTL, окна отмены |
| WebSocket, чаты | NOT_IMPLEMENTED | в Home Services есть образец (ADR-021, ADR-022) |
| Push | NEEDS_EXTENSION | backend outbox есть, выключен; приложения регистрируют устройство только в HS |
| Финансы, платежи, комиссии | NEEDS_EXTENSION | прямая оплата есть, комиссия 0; online BLOCKED (нет PSP) |
| Отзывы, рейтинги, избранное | READY (backend) | избранные салоны, не мастера |
| Геолокация и карты | NEEDS_EXTENSION | сортировка по расстоянию; геокодер только в HS |
| Аналитика, маркетинг, акции | NOT_IMPLEMENTED / BLOCKED | маркетинг внутри HS, ADR-014 требует извлечения |
| Observability, безопасность, масштабирование | NEEDS_EXTENSION | метрики и CI есть; нет rate limit, алертов, бэкапов по расписанию, нагрузочных тестов |
| Дизайн-референсы | READY как концепты | 143 экрана в матрице; визуальное соответствие не подтверждено ни для одного |

## Устаревшие документы (не изменялись: принадлежат другим потокам)

- `docs/production/beauty/PROGRESS.md`: «нужны `KC_*`» - уже заданы (run 52355043597).
- `docs/production/beauty/IMPLEMENTATION_PLAN.md`: «Not deployed» - DEV развёрнут.
- `design/beauty/*/README.md`: часть пунктов «Missing» уже есть в OpenAPI 0.8.0.
