# ZANGAR-SRE: состояние

Идентификатор: **ZANGAR-SRE** (постоянный, задан владельцем 2026-12-30). Область: Observability, Performance & Reliability
четырёх приложений, backend, баз данных и платформенных сервисов. Ветка: `claude/loving-ride-4k35pa`.

Ограничения: без платных ресурсов до согласования бюджета; без нагрузки и изменений в Production без разрешения; в логах,
метриках и трассах нет PII, токенов и паролей; одна система мониторинга (`infrastructure/observability`,
`packages/zangar_observability`, `docs/engineering/observability`), параллельных не заводим.

## Матрица готовности

Статусы: CODE (код есть), TESTED (проверено локально или в CI), DEV (проверено на DEV), PROD. Ничего из списка пока не
проверено на DEV или PROD.

| # | Направление | Статус | Что есть и чего нет |
|---|---|---|---|
| 1 | Структурированные логи | TESTED | ECS JSON, correlation id UUIDv4 в MDC. Централизованного сбора логов backend с Render нет |
| 2 | OpenTelemetry, tracing | CODE | Конфиг Java agent, Collector с очисткой атрибутов, Tempo. Агент не подключён ни к одному сервису |
| 3 | Prometheus метрики | TESTED | Четыре backend и свои метрики. Scrape `platform-core` добавлен |
| 4 | Grafana | TESTED | 17 панелей, `verify.sh` |
| 5–6 | Мобильный мониторинг, crash, ANR | CODE | Crashlytics и Performance в `zangar_observability`, сбор выключен до privacy review. Данных нет |
| 7 | Spring, Keycloak, PostgreSQL, WebSocket | CODE | Правила сервисов и Identity теперь загружаются стеком. `postgres_exporter` не развёрнут |
| 8 | Latency, throughput, errors | TESTED | Гистограммы у четырёх сервисов |
| 9 | SLI, SLO, error budget | TESTED | `slo.yml`, burn-rate алерты, `zangar-17`. SLA не объявлен (решение владельца) |
| 10 | Health, readiness, liveness | TESTED | Liveness без БД. Render использует readiness: см. решения владельца |
| 11 | Timeout, retry, breaker, bulkhead | TESTED | Исправления 2026-12-30 (ниже); сетевые вызовы вынесены из транзакций (кроме фонового удаления аккаунта) |
| 12 | Пулы соединений | CODE | Алерты `PoolPressure`, `ShardPoolExhausted`. `statement_timeout` 30 с задаётся на роли БД (скрипты bootstrap и Terraform cloud), не в приложении |
| 13 | Synthetic и load | TESTED | Blackbox-пробы (целей по умолчанию нет), lab в `scripts/reliability`, `infrastructure/database-load` |
| 14 | Capacity, performance budgets | CODE | API-бюджет в `quality-nightly`. Мобильных бюджетов и модели мощности нет |
| 15 | Alerting без дублей | TESTED | `inhibit_rules`, группировка. Конфиг Telegram готов, токен и chat id не заведены, доставка не проверена |
| 16 | Incident management, runbooks | CODE | `INCIDENT_MANAGEMENT.md`, runbooks. Учений не было |
| 17 | DR и восстановление | TESTED (синтетика) | `database-dr.yml`, `identity-dr.yml`. Копий вне провайдера нет |
| 18 | Reliability dashboard в Control | TESTED | Экран мониторинга показывает доступность и остаток error budget пяти сервисов; без Prometheus — «Не настроено». Референса экрана у владельца нет |

## Показатели надёжности

Измерений с DEV и PROD нет: стек не развёрнут. Локальные нагрузочные результаты:
`docs/engineering/observability/LOAD_TEST_RESULTS.md`. Цели: `docs/engineering/observability/SLO.md`.

## Исправлено 2026-12-30 (аудит, P1)

- Приложения client, business, pro: ошибка keystore или keychain при старте оставляла вечный splash.
- Realtime (все приложения): зависший replay после переподключения оставлял экраны устаревшими (в Pro и Control без
  таймаута).
- Push: запрос без таймаута блокировал регистрацию устройства до перезапуска.
- Home: все фоновые задачи шли в одном потоке; медленная отправка push задерживала sweep дедлайнов и проверку токенов
  WebSocket. Теперь пул 3 (Beauty 2).
- Identity SMS: прерванная half-open проба навсегда оставляла circuit breaker открытым.
- Home: при медленном feature-flags все запросы после TTL ждали до 3 с; теперь ждёт один.
- Два лога печатали текст исключения (мог содержать значения SQL).

## DEV (2026-12-31)

- Ежедневная проверка снаружи: `.github/workflows/dev-reliability.yml` (`scripts/reliability/dev_check.py`). Telegram
  при наличии секретов репозитория `TELEGRAM_BOT_TOKEN` и `TELEGRAM_CHAT_ID` (пока не заведены).
- Найдено по логам Render: `zangar-dev-feature-flags` засыпает, его запуск занимает около 70 с. Всё это время Beauty на
  DEV отвечает как выключенная (fail closed), а Home ждёт до 3 с раз в TTL и остаётся открытой. Без платного инстанса
  не устраняется: постоянный прогрев израсходовал бы общие бесплатные часы Render.
- Непрерывных метрик, центральных логов и трасс на DEV нет: стеку нужен хост (решение владельца).
- #1191 влит (721e365e); первый запуск `dev-reliability.yml` из main прошёл (run 53033816969), 5 сервисов ok.
- Память DEV на Render 31.12 с 15:00 UTC, пики 15-минутных точек при лимите 512 МБ: identity ~412, home ~350,
  beauty ~281 МБ. Расход Java-агента не измерен.
- Сбор метрик облачных узлов настроен после #1199: `prometheus.cloud.yml` (`cloud-config.sh`), нужны
  `METRICS_CLIENT_SECRET`, `TLS_CA_B64`, `METRICS_TOKEN_URL`. Проверено локально: настоящий Prometheus 3.5.0, тестовый
  token endpoint и TLS-цель с CA из `tls-certificates.sh`; на облаке не проверено. Клиент применён в Keycloak DEV (run 53044983163, ZANGAR-SECURITY); образы с #1199 на DEV не выкачены.

## Изменено, но не подтверждено на DEV

- 2027-01-01 (подробности в [DEV.md](DEV.md)): лимит `uri` в метриках Home и Beauty 100 → 1000; Beauty и Home не
  обрывают соединение с Feature Flags через 1 с; `info` не уходит в Telegram; у правил сервисов и Identity есть ссылки
  на runbook.
- Home: гостевой лимит 180/мин считался по адресу прокси, то есть был общим на всех. Теперь берётся `X-Forwarded-For` с
  `ZANGAR_RATE_LIMIT_PROXY_HOPS` (по умолчанию 1). Сколько записей добавляет Render, не проверено: если больше одной, лимит
  всё ещё общий. Проверить заголовок на DEV и задать число в Terraform.

## Проверки 2026-12-30 (локально)

Home и Beauty `gradlew test`, `sms-otp` tests, `zangar_identity`, `zangar_realtime`, `zangar_push`, `flutter analyze` и
`flutter test` приложений, `python -m unittest discover -s tests` (467, 6 пропущено), скрипты quality,
`infrastructure/observability/verify.sh`. Gradle брал зависимости из зеркала Maven Central (429 с этой машины).

## Открытые задачи

1. Сетевые вызовы внутри `@Transactional`: приглашения и подтверждения загрузок в Home и Beauty исправлены. Удаление
   аккаунта оставлено намеренно: блокировка заявки держится на время вызовов, чтобы отмена не прошла посередине; это
   фоновая задача с одним соединением.
- Для ZANGAR-DB (не воспроизведено): `ShardEntities` сопоставляет `orderphoto` таблице `booking_photo`, а фото заказа
  лежат в `order_photo`. На нескольких шардах view, confirm и delete перенесённого фото могут уйти на primary.
2. **P2.** Роль `flags_app` вне Terraform cloud (локальная и Neon) без `statement_timeout`; `lock_timeout` не задаём: ожидание
   блокировки уже ограничено `statement_timeout`; executor'ы STOMP без границ очереди;
   profile читает Keycloak синхронно; Beauty не объединяет запросы флагов; `shutdownNow` без ожидания в push и pro-role.
3. SLO в Control: латентность (доля быстрых запросов) пока не показана.
4. `zangar_provider_up` и `zangar_mobile_crashes_total` есть в алертах и Control как зарезервированный контракт
   (`METRICS_CATALOG.md`); источников нет, эти алерты не сработают, пока не появятся агрегаторы.
5. Подключить OTel agent и проверить сквозную трассу; сбор логов backend.

## Согласовано с ZANGAR-CLOUD (их PR #1141, только код)

- Отдельный хост мониторинга в VPC (пока только kz-prod), Prometheus забирает метрики сам; цели пишет их Terraform.
- Замечания ревью #1152: Prometheus монтирует весь `credentials/` и может читать токен бота (тот же uid).
- Открыто: OAuth2-клиент для сбора метрик вместо токенов-файлов (требование ZANGAR-SECURITY, клиента ещё нет); TLS на
  хостах приложений до PROD; внешней проверки, что сам хост мониторинга жив, нет.

## Решения и блокеры (владелец)

- Решено владельцем 2026-12-31: алерты идут в Telegram, дежурный — владелец; варианты размещения мониторинга и их
  стоимость считает ZANGAR-CLOUD. Вариант и бюджет ещё не выбраны, без хоста алерты никого не будят.
- Решено владельцем 2027-01-01 (передано ZANGAR-ORCHESTRATOR): платного хостинга мониторинга до PROD нет, Telegram
  подключить сейчас. Шаги владельца: [DEV.md](DEV.md).
- Privacy review для включения диагностики мобильных приложений.
- Health check Render: readiness (проверяет БД, защищает деплой) или liveness (отказ БД не перезапускает инстансы).
- Цели RPO/RTO и внешние копии баз (`docs/database/BACKUP_DISASTER_RECOVERY.md`).
- SLA.

## PR

- #1110 (смержен 2026-12-31, `5560f69`): исправления P1, алерты по error budget, synthetic-пробы.
- #1117 (смержен 2026-12-31, `e2e237a`): Keycloak вызывается до транзакции принятия приглашения.
- #1123 (смержен 2026-12-31, `2aece98`): фото заказа, отзыва, поддержки и спора копируются вне транзакции.
- #1131 (смержен 2026-12-31, `03cfd5f`): аватар, фото работ и изображения каталога копируются вне транзакции.
- #1137 (смержен 2026-12-31, `81fd70f`): то же для Beauty; `gradlew test` Beauty — 215, 0 падений.
- #1143 (смержен 2026-12-31, `51518b4`): метрики хостов, алерты по диску и памяти, постоянные тома Loki и Tempo.
- #1152 (смержен 2026-12-31, `d54a5c0`): получатель Telegram в Alertmanager (v0.32.0, ради `chat_id_file`); доставку на
  хост делает ZANGAR-CLOUD (#1154).
- #1159 (смержен 2026-12-31, `ab7a9c3`): доступность и error budget на экране мониторинга Control.
- #1167 (смержен 2026-12-31, `0b8f155d`): алерт о недоставке алертов (`AlertDeliveryFailing`).
- #1173 (смержен 2026-12-31, `f43701dd`): node_exporter на самом хосте мониторинга. `main-gate` зелёный.
- #1172 (ZANGAR-CLOUD, проверен ZANGAR-SRE на `9eed979a`): трассы и логи backend по TLS на collector. В Loki только
  служебные поля, тексты и стеки отбрасываются. Расход памяти агентом не измерен.
