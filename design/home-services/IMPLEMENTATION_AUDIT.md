# Home Services — аудит при передаче проекта

Дата среза 2026-12-05 (UTC). База сравнения `ADatkashov/zangar main @ d4b198addb41495df8abcc174a805dd4f339693f`. Историческая версия аудита сохранена в истории Git. Состояние поставки и следующая задача в [NEXT_TASK.md](../../NEXT_TASK.md).

## 1. Git и фактический main

Клон чистый, `origin` указывает на `https://github.com/ADatkashov/zangar.git`. Локальные HEAD, origin/main и ответ API GitHub совпали. PR #86–98 смержены. Более новых и открытых PR на момент среза не было. GitHub вернул 77 веток. История #86–98 содержит squash merge, поэтому исходные SHA в старых ветках не являются предками main. `git cherry` показал 22 ветки с патчами без эквивалента на main, включая 3 служебные `ccr-*`. Ни одна не выбрана как база разработки. [История main](https://github.com/ADatkashov/zangar/commits/main/) · [PR #98](https://github.com/ADatkashov/zangar/pull/98)

| PR | Содержание на main | SHA |
| --- | --- | --- |
| #86, #87, #89 | Stitch, общий дизайн-пакет, миграция Client | `4758013`, `befcdab`, `807224f` |
| #88, #93, #96, #98 | Lifecycle V3, сметы V4, фото V5, отзывы и споры V6 | `8da93f4`, `c285a7e`, `e0345db`, `d4b198a` |
| #90, #92, #94, #95 | Pro, Business, сметы Pro, согласование цены в Client | `d4b23bb`, `453fb08`, `77c268d`, `3e24dc1` |
| #91, #97 | Handoff | `c5c2adf`, `a0c462a` |

## 2. Архитектура и стек

| Компонент | Граница ответственности и зависимости |
| --- | --- |
| Client, Pro, Business | Три Android-приложения Flutter. Независимые CI и APK. Каждый использует общий дизайн, Identity SDK и собственный HTTP-адаптер к Home Services. Клиентские приложения не присваивают себе роль или tenant. |
| Control | Роль, OIDC-клиент и административная область backend существуют. Flutter- и web-приложения отсутствуют. |
| Identity | Отдельный Keycloak 26.8.2 с realm-as-code, phone OTP SPI, тестовым SMS-адаптером, passkeys, recovery, сменой телефона, guard административного контура. Отдельные контейнер, pipeline, Realm/DB deploy и DR. SDK в `packages/zangar_identity` владеет PKCE S256, state/nonce, restore, refresh и logout. Native OTP для Client следует ADR-009. |
| Home Services | Отдельный Java 21 / Spring Boot 4.2.0 / Gradle 8.14.3 сервис. Модули booking, security, web. OpenAPI 3.1, версия контракта 1.5.0, 51 операция (V7 влит, на DEV ещё не применён). Spring Security проверяет issuer, JWKS/RS256, audience, timestamps, subject и при настройке azp. Springdoc 3.2.1 публикует runtime-описание. |
| Данные | Flyway V1–V6. Миграции и runtime используют отдельные роли. PostgreSQL 16 в CI и локальном Compose. DEV-проекты Neon описаны для PG17. Home Services и Keycloak имеют разные базы, проекты и Terraform state. |
| Изоляция | Consumer привязывается к `sub` заказа, Business к `partner_member`, Pro к `specialist.subject` и назначению. Control имеет выделенные роль и audience, с операциями глобального управления. Требуемая для будущего Control детализация разрешений и областей доступа ещё не реализована. |
| Shared packages | `zangar_design`: Material 3, токены Manrope/Inter, темы, карточки, badges, состояния, goldens. `zangar_identity`: общий Dart протокол и сессия. Android-сборки CI используют Flutter 3.50.1 / Dart 3.14.0 и Android Gradle wrapper 9.5.0. |
| Инфраструктура | Terraform 1.17.2 в CI, Render provider 1.9.1, Neon 0.18.0, HCP Terraform `zangar-dev` и `zangar-identity-dev`, Render Free, GHCR. GitHub Actions управляет образами, миграцией и релизом по digest. |
| Наблюдаемость | Home Services имеет Actuator readiness/liveness, correlation ID, структурированные логи, Micrometer. Identity имеет аудит, метрики и файлы alert/dashboard. Фактическая доставка метрик в общий стек не подтверждена. |
| Остальная платформа | `geography` и `feature-flags` — CI fixtures. Остальные бизнес-бэкенды остаются целями реестра. Реальной интеграции Maps, платежей, уведомлений и общего product flag в Home Services нет. Object Storage выключен настройкой по умолчанию. |

ADR-001–003 и 005–007 отражены в независимых сборках, владении данными и OIDC. Фактический ADR-008 расходится с текстом в части org claim, tenant column в каждой таблице, ES256 и state на каждый backend: действующий token contract исключает org claim, scope выводится из БД, декодер ограничен RS256, Terraform state разделён по среде/платформе. Следующие изменения сохраняют действующие границы. [ADR](../../architecture/adr) · [Контракт токена](../../platform/identity/contract/token-contract.md)

## 3. Что реализовано

- Lifecycle заказа: pending → confirmed → assigned → accepted → en_route → arrived → in_progress → completed. Отмена, отклонение, возврат, перенос и переназначение. Конкурентные изменения и активные слоты защищаются условными обновлениями и ограничениями БД; аудит пишется в `booking_event`.
- Каталог, слоты, создание заказа с idempotency key, Client-история заказов, UI статуса и согласования цены. V4 блокирует завершение при открытой смете. Pro может предложить и отозвать смету, пройти этапы заказа. Business ведёт очередь, подтверждает, отклоняет, назначает, заменяет, отменяет, читает список команды.
- V5 хранит резервирования и метаданные, ограничивает количество и проверяет наличие объекта при подтверждении. При дефолтной настройке возвращается `503 storage_not_configured`.
- V6 даёт один отзыв на завершённый заказ и максимум один открытый спор одновременно. Есть чтение Client и Business, очередь Control, однократное решение Control, история записей и audit trail. UI этих операций на baseline отсутствует.

## 4. Что остаётся

Приоритеты MVP: Client отзывы/споры, отдельный Control с серверными правами, реальный S3 adapter и фото во всех ролях, завершение Business/Pro, подтверждение завершения Client, уведомления, Maps через утверждённую границу, visual verification, live DEV и multi-role E2E. Бизнес-управление услугами частично поддержано API, расписание, геозоны, полноценные реестры и аналитика требуют контрактов. Дополнительные направления пока остаются вне Home Services.

## 5. Технический долг

- `BookingApiTest.partnerDeactivatesOnlyOwnOfferAndItLeavesTheCatalog` ищет свой результат в Almaty с общим LIMIT 100. JobFlow уже вынесен в другой город, но это утверждение всё ещё зависит от загрязнённой общей базы.
- CI path filters у приложений учитывают общий SDK, дизайн и OpenAPI. Общий вычислитель affected components при изменении `zangar_design` попадает в консервативный fallback и помечает все сервисы. Следует сузить селектор и проверить consumer gates отдельных workflows.
- Мобильные полные сборки имеют одинаковый version code и эфемерную debug-подпись. APK одного CI run может потребовать отдельной установки из-за отличающегося сертификата. Смену схемы подписи согласовывает владелец.
- Нет Home Services restore rehearsal после V6, единого продуктового E2E и визуальной проверки всех актуальных экранов.

## 6. Безопасность

- **Блокер DEV.** `Home Services DB verify` запускает тест, который дважды меняет пароль рабочей роли и переводит её в NOLOGIN на выходе. На уже развёрнутом сервисе имеющиеся настройки Render после этого не позволят открыть новые соединения. Нужно безопасное обновление схемы с проверкой разрешений и сохранением credentials. `ci-db-privileges.sh` также маскирует код возврата Flyway конструкцией `| grep ... || true`; убрать это при исправлении.
- **Блокер входа Pro в DEV.** В Terraform defaults Home Services allow-list разрешает Client, Business и Control, без `zangar-pro`. Фактический список в Render приватен; конфигурация для всех ролей проверяется до релиза. Открывать CORS для Control Web следует точным списком origin при добавлении web-клиента. В текущем Spring коде CORS-конфигурации и общего rate limit для бизнес-API нет.
- **Владелец.** История handoff описывает утечку прежнего Render API key в публичных логах. Факт ротации и удаления логов в текущей сессии не подтверждён, значение не читалось. [Запуск 47376225168](https://github.com/ADatkashov/zangar/actions/runs/47376225168) · [Запуск 47375677699](https://github.com/ADatkashov/zangar/actions/runs/47375677699)
- Job CI на baseline проверил привилегии на PostgreSQL 16, включая append-only, запрет DDL/DELETE/TRUNCATE и запрет доступа к Flyway history. Live DB для V6 и тесты Control Web XSS/CORS ещё не пройдены.

## 7. DEV

Home Services отвечает `200 {"status":"UP"}` на readiness, каталог без токена возвращает 401. Исторически V1–V2 и предыдущий образ развернулись в workflow 47393263600, а live smoke 47395624202 прошёл. Свежих запусков DB/deploy для V3–V6 нет, точная текущая ревизия работающего контейнера и состояние Flyway в Neon не подтверждены прямым доступом. Живой Springdoc ответил HTTP 200 и перечислил 14 операций без Pro, смет, фото, отзывов или споров. Его служебное поле версии — v0. Новый подписанный образ доступен из Actions `47556325100`, digest `sha256:dc109ee3e60760e6289ca68c5739b764a5c5ba3a3e42a4b2e596ba9cc687a791`. История Identity фиксирует поднятый DEV, native OTP и проверку на Samsung владельцем для прежней сборки Client. Проверка ролей на актуальных трёх APK ещё нужна. [Home Services Deploy](https://github.com/ADatkashov/zangar/actions/workflows/home-services-deploy.yml) · [Образ](https://github.com/ADatkashov/zangar/actions/runs/47556325100)

## 8. CI/CD и CodeRabbit

- На baseline успешны Architecture Gate `47556325156`, Home Services `47556325151`, Home Services Image `47556325100`, Secret Scan `47556324995`. API Actions показал 31 активный workflow и 80 последних успешных запусков. Отдельные выборки за всю историю вернули 89 failures, 45 cancellations, 0 queued и счётчик 3 in_progress без записей в payload. Последний видимый failure main `Identity Realm Apply` #47519819036 соответствует проверке drift, после которой применили realm в #47521101416.
- API ветки сообщает `protected=false`, список применимых rules пуст. Endpoint полного branch-protection вернул 403. Environments API перечисляет `dev`, `dev-plan`, `identity-dev-plan` с пустыми правилами в видимом ответе. Рабочие проверки и политика согласования из инструкций остаются обязательными. Изменение правил GitHub остаётся решением владельца.
- На срезе API показывает 487 артефактов. Три DEV APK выгружены из успешных workflow, SHA-256 файла совпал с опубликованным, схема подписи v2 проверена официальным Android apksig. Исходные версии Client `3e24dc1`, Pro `77c268d`, Business `453fb08`; деревья приложения, пакетов и workflow совпадают с baseline. [Client](https://github.com/ADatkashov/zangar/actions/runs/47555383664/artifacts/15947996341) · [Pro](https://github.com/ADatkashov/zangar/actions/runs/47555010945/artifacts/15947537636) · [Business](https://github.com/ADatkashov/zangar/actions/runs/47553457962/artifacts/15946644244)
- #86: 17 незакрытых inline threads, все outdated. Исправления для `note`, ошибок 400/422, optional rating/review count, ссылок PRO-003/004/005 и CTRL-001/002, dark muted, 38 rounds и dark screen IDs видны на main. Для оставшихся ссылок на прежний lifecycle см. актуализированную матрицу. #87: rate limit, #88: rate limit и повторный trigger после merge, без inline findings. #89–98: auto-review skipped. Автообзор пропущен через политику CodeRabbit для репозиториев с <10 звёзд. [PR #86](https://github.com/ADatkashov/zangar/pull/86) · [PR #88](https://github.com/ADatkashov/zangar/pull/88) · [PR #98](https://github.com/ADatkashov/zangar/pull/98)

## 9. Дизайн

В Git 51 PNG, из них 3 концепции, 20 Client light, 15 Client future, 5 Client dark, 5 Pro, 1 Business, 2 Control. Реестр артефактов называется `SCREEN_REGISTRY.md`. Stitch MCP в текущей сессии отсутствует, извлечение оригиналов приватного проекта не подтверждено. Осмотрены PNG FUT-03 (отзыв), FUT-06 (спор). Для реализации подходят их структура формы, контекст заказа, карточки, rating и список причин. Источник заполнения, доступность отправки и тексты определяются контрактом. Дизайн помечает функции Future до V6 и содержит элементы без контракта (теги отзыва и обещание модерации). Нужны goldens light/dark, проверка RU/KK/EN, 320 dp/200 %, визуальное сравнение с PNG и проверка устройства. [Проект Stitch](https://stitch.withgoogle.com/projects/1020489410004847614) · [Реестр PNG](SCREEN_REGISTRY.md) · [Доступность](design-review/ACCESSIBILITY.md)

## 10. Baseline проверок

| Проверка | Фактический результат |
| --- | --- |
| Local architecture/CI YAML | 23 Python-теста, registry validation, 32 YAML workflows/actions успешно. |
| OpenAPI | YAML 3.x разбирается, версия 1.5.0, 51 операция. Backend contract-drift в Home Services CI зелёный. |
| Backend/DB в CI | На точном baseline Gradle test + bootJar, Testcontainers PG16, отдельно container smoke, Flyway применил 6 миграций и повторно проверил schema v6, privilege suite 6/6, Trivy CRITICAL fixable 0. Отчёт #98 содержит 68 Gradle tests на свежей базе предыдущего агента. |
| Flutter в CI | У всех трёх приложений успешны analyze, unit/widget, проверка client security и DEV APK на последних изменениях приложения. Это тесты с fake network/browser для UI. |
| Secret scan | Gitleaks на baseline зелёный в CI. |
| Terraform | Успех последних scoped CI проверок terraform fmt/init/validate/Trivy зафиксирован в Actions. На baseline terraform-файлы не менялись. Новый live plan и restore этой сессией не выполнялись. |
| Cloud local | Docker доступен через управляемый сокет. Первая попытка Gradle дошла до wrapper 8.14.3 и остановилась на отсутствии javac; JDK и Flutter устанавливаются для повторных локальных проверок. |
| Live и устройства | Проверены публичные HTTP readiness и отсутствие доступа к каталогу без токена. На этих APK ещё нет Android emulator/device E2E. Нет Object Storage E2E, Control Web и безопасной проверки схемы V6 на активной DB. |

## 11. Расхождения документации и реализации

- Старые части NEXT_TASK, Home Services README и service registry описывают отсутствие DEV/Control audience и только V2. DEV существует, а main содержит V6 и отдельный Control audience. Прошлые статусы датированы, актуальная точка входа вынесена в верх NEXT_TASK.
- Terraform README говорит о backend S3 без state и без apply, ADR-005 и HCP workflow подтверждают обратное. Identity runbooks имеют исторический лимит 2 GB, тогда как текущие DEV-конфигурации используют Free.
- SDK README и app design notes предшествуют настоящим адаптерам и общему design package. Pro README предшествует оценкам. Старые screenshots Client используют fixture и отдельный Stitch project; их наличие не доказывает текущую визуальную приёмку.
- Capability matrix и flow plan должны отражать V6, сохраняя исторические подписи PNG. Текущая опора — contract и [матрица](BACKEND_CAPABILITY_MATRIX.md).

## 12. План реализации

1. Handoff и матрица в отдельном PR. В отдельном PR закрыть риск блокировки рабочей роли, проверить сохранение логина при миграции, повторяемость каталога и DEV-настройку Pro. После зелёных gates подготовить миграцию, подпись образа, rollback/readiness и smoke.
2. Client отзывы и споры на V6, RU/KK/EN, light/dark, widget/contract/golden. Выгрузка DEV APK сразу после release gates, smoke только при подходящем DEV backend.
3. Control с существующим Keycloak и server-side authorization. Сначала web identity и действующие очередь/решение спора, затем нужные контракты реестров и аудита.
4. S3 adapter с локальными интеграционными сценариями и UI. Дальше Business, Pro, completion state machine, уведомления, Maps и hardening. Зависимые платные интеграции остаются выключены до решения владельца.
5. Multi-role E2E на реальном стеке и устройство, визуальное сравнение, release и обновлённый handoff.
