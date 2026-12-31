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
7. На каждом узле (через bastion): `fetch-secrets.sh <service> <secret-id>`, `deploy.sh release <service> <image>`.
8. A-записи `id.`, `flags.`, `home.`, `beauty.<domain>` на `public_address`.
9. Smoke-тесты и проверки `docs/*/PRODUCTION_READINESS.md`.
10. Когда всё здорово: `wait_for_services = true` — после этого обновление группы ждёт health checks новых узлов.

## Релиз

По одному сервису, по одному узлу: `deploy.sh release …` → health → следующий узел. Образ только по digest. После
успешного релиза обновить `ZANGAR_IMAGE` в Lockbox: по нему `boot.sh` поднимает сервис на новом или пересозданном узле.
Flyway запускается отдельным шагом до релиза; миграции expand-contract, поэтому откат образа безопасен.

## Откат

`deploy.sh rollback <service>` на каждом узле и вернуть прежний `ZANGAR_IMAGE` в Lockbox. Схема БД не откатывается.
Инфраструктура: вернуть коммит, новый план.

## Замена узлов

Новый узел группы сам получает секреты и запускает образы из `ZANGAR_IMAGE`. Пока `wait_for_services = false`, группа
считает узел готовым сразу после SSH, поэтому до STAGE-проверки с `true` замену узлов делать только вручную и по одному.
Это поведение проверено только тестами скриптов, не на реальном облаке.

## Пока не сделано

Pipeline, который обходит узлы через bastion, переносит образы из GHCR в реестр РК и обновляет `ZANGAR_IMAGE`. Образ
Keycloak требует своих переменных (`KC_*`) в Lockbox; кластер из двух узлов проверен локально на Keycloak 26.8.4
(`compose.identity.yaml`), в облаке — проверить на STAGE.
