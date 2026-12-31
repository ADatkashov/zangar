# Production deployment и rollback (для `kz-stage` / `kz-prod`)

## Первичный запуск (каждый шаг с платой или PROD — с разрешения владельца)

1. Folder, сервисный аккаунт Terraform, HCP workspace `zangar-kz-<env>` (execution mode local). Сначала `kz-platform`
   (реестр), затем окружение.
2. Домен и сертификат Certificate Manager; `certificate_id` в переменные. Для PROD закрепить `image_id`.
3. `terraform plan` → проверка → `apply` того же плана (`wait_for_services = false`).
4. Выходы `runtime_service_account_ids` окружения добавить в `puller_service_account_ids` платформы и применить
   `kz-platform`: без этого узлы не смогут скачивать образы.
5. Сгенерированные пароли ролей взять из Connection Manager и записать в Lockbox `zangar-<env>-<service>` вместе с
   остальными переменными и записью `ZANGAR_IMAGE` = `registry.yandexcloud.kz/…@sha256:…`. Runtime-роли: `home_services_app`,
   `beauty_app`, `flags_app`, `platform_core_app`, `keycloak_app`; миграции: `home_services_migrator`,
   `beauty_migrator`, `platform_migrator`, `keycloak_migrator`.
   Для внутренних вызовов: `FEATURE_FLAGS_URL=http://host.docker.internal:8083`.
6. С узла приложения (только узлы приложений имеют доступ к БД), под ролью-мигратором каждой базы:
   - `REVOKE ALL ON DATABASE <база> FROM PUBLIC;` затем `GRANT CONNECT ON DATABASE <база> TO <runtime-роль>;`
   - миграции Flyway, затем `ops/runtime-grants.sql` сервиса с его runtime-ролью вместо `:runtime_role`, затем
     `ops/check-runtime-grants.sql`, где он есть;
   - для базы `keycloak` вместо Flyway: `CREATE SCHEMA keycloak; GRANT USAGE, CREATE ON SCHEMA keycloak TO
     keycloak_app;` (таблицы Keycloak создаёт сам; `KC_DB_SCHEMA` задан в `compose.identity.yaml`).
   Скрипты `*bootstrap*role.sql` на managed PostgreSQL не запускать: роли и их таймауты уже задаёт Terraform.
7. Сертификат узлов (раздел «TLS до узлов», шаги 1–2). Узлы созданы раньше, чем секрет заполнен, поэтому сами прокси
   не запустят: на каждом узле `sudo /opt/zangar/fetch-secrets.sh tls <id секрета zangar-<env>-tls>` и
   `sudo /opt/zangar/tls-proxy.sh <сервисы узла>` (приложения: `home-services beauty feature-flags platform-core`;
   identity: `identity`). Без этого проверки балансировщика не пройдут, а локальные проверки релиза этого не заметят.
8. На каждом узле (через bastion): `fetch-secrets.sh <service> <secret-id>`, `deploy.sh release <service> <image>`.
9. A-записи `id.`, `flags.`, `home.`, `beauty.<domain>` на `public_address`.
10. Smoke-тесты и проверки `docs/*/PRODUCTION_READINESS.md`.
11. Когда всё здорово: `wait_for_services = true` — после этого обновление группы ждёт health checks новых узлов.

## Релиз

1. Перенести подписанный образ в реестр РК: `COSIGN_IDENTITY_REGEXP='^https://github.com/ADAtkashov/zangar/\.github/workflows/' mirror-image.sh ghcr.io/…@sha256:… registry.yandexcloud.kz/<реестр>/<имя>`
   (проверяет подпись cosign, копирует без пересборки, digest сохраняется).
2. Миграции Flyway отдельным шагом; они expand-contract, поэтому откат образа безопасен.
3. `rollout.sh <service> <образ@sha256:…> <узел>…` — по одному узлу; при отказе узла уже обновлённые возвращаются на
   прежний образ (подпись проверяется только при копировании). С `ZANGAR_LOCKBOX_SECRET_ID` и свежим `YC_IAM_TOKEN` сначала проверяет, что секрет принадлежит этому сервису, а после успеха записывает `ZANGAR_IMAGE`, по которому
   `boot.sh` поднимает сервис на новом узле. Узел, созданный во время выкладки, получит ещё прежний образ.

Сейчас выкладка запускается с машины оператора из `admin_cidrs`. Ручной job
`infrastructure/gitlab/templates/release.gitlab-ci.yml` выключен и не заработает без отдельного release runner с
постоянным адресом: у обычных runners закрыт SSH, а адрес их NAT не постоянный. Такой runner и доступ к bastion нужно
согласовать с ZANGAR-SECURITY и ZANGAR-CICD. После пересоздания узлов обновить `known_hosts`.

## Откат

`deploy.sh rollback <service>` на каждом узле и вернуть прежний `ZANGAR_IMAGE` в Lockbox. Схема БД не откатывается.
Инфраструктура: вернуть коммит, новый план.

## Замена узлов

Новый узел группы сам получает секреты и запускает образы из `ZANGAR_IMAGE`. Пока `wait_for_services = false`, группа
считает узел готовым сразу после SSH, поэтому до STAGE-проверки с `true` замену узлов делать только вручную и по одному.
Это поведение проверено только тестами скриптов, не на реальном облаке.

## TLS до узлов

Балансировщик и узел мониторинга обращаются к сервисам только по TLS: на каждом узле `tls-proxy.sh` (nginx, уровень
TCP) слушает порт сервиса + 1000 и передаёт на сам сервис. Открытые порты сервисов правилами сети не доступны.

1. На машине оператора: `tls-certificates.sh <новый каталог>`. `ca.key` хранить вне сети.
2. В секрет `zangar-<env>-tls` положить `TLS_CERT_B64` и `TLS_KEY_B64` (`base64 -w0 host.crt` и `host.key`), в
   `zangar-<env>-monitoring` — `TLS_CA_B64` из `ca.crt`. `host.key` после этого удалить.
3. Замена сертификата: обновить секрет, затем на каждом узле повторить `fetch-secrets.sh tls <id>` и
   `tls-proxy.sh <сервисы>`, строго по одному узлу и проверяя каждый (пересоздание прокси рвёт его соединения), или
   заменить узлы. Несовпадающую пару сертификата и ключа скрипт не примет. За сроком (397 дней) автоматически никто не следит.

Ограничение: по документации Yandex балансировщик не проверяет сертификаты узлов. TLS защищает от прослушивания, но
не от подмены узла внутри VPC. Не проверено в настоящем облаке, включая проверки здоровья по TLS. Там же проверить, отвергнет ли балансировщик чужой
сертификат, если задать ему CA (`validation_context.trusted_ca_bytes`). Ключ у узлов приложений и identity общий.
Образ прокси тянется из Docker Hub (по digest, с повторами); перед PROD перенести в реестр РК и задать
`ZANGAR_PROXY_IMAGE`.

## Мониторинг

Стек `infrastructure/observability` принадлежит ZANGAR-SRE; здесь только узел, сеть и доставка. Включается
переменной `monitoring` (сейчас только `kz-prod`; в DEV и STAGE мониторинга нет). Узел 2/4 без публичного адреса,
образы Docker и тома Prometheus и Grafana на отдельном диске, который переживает замену узла. Изменение
cloud-init заменяет узел; после замены повторить шаг 2. Размер диска не измерен.

1. Задать `GRAFANA_PASSWORD` и `TLS_CA_B64` в секрете `zangar-prod-monitoring` (позже и `METRICS_CLIENT_SECRET`: он пишется в
   `credentials/metrics-client-secret`, 0400, пользователь Prometheus).
2. `monitoring-release.sh <адрес узла> prod` с `ZANGAR_SSH_OPTS` для перехода через bastion.
3. Grafana слушает только `127.0.0.1:3000` узла: открывать SSH-туннелем.

Таймер `zangar-monitoring-targets` раз в минуту пишет в `targets/` адреса узлов групп (`node-apps-cloud.json`,
`node-identity-cloud.json`, порт 9100 `node_exporter`). Цели метрик сервисов (`home`, `beauty`, `flags`, `core`)
по умолчанию не пишутся (`ZANGAR_SERVICE_TARGETS`): нет ещё клиента Keycloak для токенов, и `prometheus.yml` должен
доверять CA (`ca_file: /run/credentials/app-ca.crt`, `server_name: app.zangar.internal`).

Позиция ZANGAR-SECURITY (2026-12-31): до PROD HTTP внутри VPC для scrape допустим; для PROD нужен TLS на узлах
приложений (частный CA, проверка сертификата включена). Отдельный service client только с `metrics-reader`, TTL 5 минут,
токен получает сам Prometheus (`oauth2`, client_credentials, token URL только по TLS), `/actuator` не публикуется.

Открыто:
- ZANGAR-SRE добавит задачу сбора `targets/node-*.json` следующим PR; пока облачные узлы не собираются вовсе.
- Клиент Keycloak `zangar-metrics` объявлен (`platform/identity/README.md`), в живых realm ещё не применён;
  `oauth2` в `prometheus.yml` не настроен.
- Трассы и логи приложений на узел не отправляются: collector не опубликован, портов 4317/4318 в сети нет.
- Loki и Tempo в compose без томов: их данные не переживают пересоздание контейнеров.
- Метрики Keycloak (порт 9000) не публикуются с узлов identity.
- Логи приложений остаются в json-file на узлах и пропадают при замене узла (пересылку берёт ZANGAR-SRE).
- За самим узлом мониторинга никто не следит; снапшотов его диска нет; канал оповещений не выбран.

## Пока не сделано

Ничего из выкладки не выполнялось против облака: `rollout.sh` и `record-image.sh` проверены тестами с заглушками SSH и
API, копирование образа — между двумя локальными реестрами. Документация Lockbox не говорит, сохраняются ли
остальные записи в новой версии; `record-image.sh` это проверяет и падает, если запись пропала. Образ Keycloak требует
своих переменных (`KC_*`) в Lockbox; кластер из двух узлов проверен локально на 26.8.4.

### Оповещения в Telegram (владелец, дежурит сам)

1. В Telegram у `@BotFather`: `/newbot`, получить токен. Написать созданному боту любое сообщение.
2. Открыть в браузере `https://api.telegram.org/bot<токен>/getUpdates` и взять `chat.id`. Токен никому не пересылать
   и не вставлять в чат с агентами, в Git и в задачи.
3. В секрет `zangar-prod-monitoring` добавить `TELEGRAM_BOT_TOKEN` и `TELEGRAM_CHAT_ID`, затем на узле мониторинга
   `sudo /opt/zangar/monitoring-up.sh prod`. Без обоих значений (или без конфигурации получателя ZANGAR-SRE в
   выкладке) оповещения никуда не отправляются, и скрипт об этом пишет.
4. На узле проверить доступность: `curl -sS -m 10 -o /dev/null -w '%{http_code}\n' https://api.telegram.org`.
   Из сети в РК это не проверялось. Затем отправить тестовый алерт и убедиться, что он пришёл.

## Трассы и логи приложений

Четыре Spring-сервиса (не Keycloak) запускаются с OpenTelemetry Java agent и отправляют трассы и логи по TLS на
collector узла мониторинга (настройки агента и очистка в collector — ZANGAR-SRE). Включается само, когда есть всё:

1. `tls-certificates.sh` выпускает и `otlp.crt`/`otlp.key`. В `zangar-<env>-tls` добавить `TLS_CA_B64`, в
   `zangar-<env>-monitoring` — `OTLP_TLS_CERT_B64` и `OTLP_TLS_KEY_B64`.
2. На узле мониторинга `monitoring-up.sh`: без сертификата порт 4318 не публикуется.
3. На узлах приложений `boot.sh` ставит агент (`otel-agent.sh`, версия закреплена по SHA-256, скачивается с Maven
   Central). На уже созданных узлах: `fetch-secrets.sh tls <id>`, `otel-agent.sh`, затем повторный релиз сервисов.
   Без агента или CA релиз идёт как обычно, без телеметрии. Выключить на узле: очистить `ZANGAR_MONITORING_IP` в
   `/etc/zangar/telemetry.env` и повторить релиз (файл агента не удалять, пока контейнеры его подключают); новые узлы
   снова включат телеметрию, пока в Terraform `monitoring = true`. Смена CA или сертификата collector: новая пара,
   секреты, `fetch-secrets.sh`, `otel-agent.sh` и пересоздание контейнеров; срок действия пока никто не проверяет.

Что попадает в Loki: collector по замыслу заменяет текст каждой записи на `application_event` и отбрасывает стеки и
сообщения. Остаются уровень, logger, `correlationId`, `event_type`, `duration_ms`, `error_code`; подробности — только
в `docker logs` на узлах. Если сервис с агентом не поднимается, `deploy.sh` при возврате запускает его без
телеметрии и пишет об этом. Оповещение `HostDiskFull` узел мониторинга, где растёт Loki, не покрывает (ZANGAR-SRE).

Не проверено в облаке и не измерено: лимиты контейнеров (768m–1g) не менялись, память агента конкурирует с heap —
проверить на STAGE до PROD. До очистки в collector телеметрия может содержать URL и сообщения библиотек (см.
документацию ZANGAR-SRE).
