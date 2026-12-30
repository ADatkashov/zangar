# Production deployment и rollback (для `kz-stage` / `kz-prod`)

## Первичный запуск (каждый шаг с платой или PROD — с разрешения владельца)

1. Folder, сервисный аккаунт Terraform, HCP workspace `zangar-kz-<env>` (execution mode local).
2. Домен и сертификат Certificate Manager; `certificate_id` в переменные.
3. `terraform plan` → проверка → `apply` того же плана.
4. Выполнить `infrastructure/scripts/*bootstrap*` и `ops/runtime-grants.sql` сервисов; сгенерированные пароли ролей
   взять из Connection Manager и записать вместе с остальными переменными в Lockbox `zangar-<env>-<service>`.
   Для внутренних вызовов: `FEATURE_FLAGS_URL=http://host.docker.internal:8083`.
5. На каждом узле: `fetch-secrets.sh <service> <secret-id>`, `deploy.sh release <service> <image@sha256:…>`.
6. A-записи `id.`, `home.`, `beauty.<domain>` на `public_address`.
7. Smoke-тесты и проверки `docs/*/PRODUCTION_READINESS.md`.

## Релиз

По одному сервису, по одному узлу: `deploy.sh release …` → health → следующий узел. Образ только по digest.
Flyway запускается отдельным шагом до релиза; миграции expand-contract, поэтому откат образа безопасен.

## Откат

`deploy.sh rollback <service>` на каждом узле. Схема БД не откатывается. Инфраструктура: вернуть коммит, новый план.

## Пока не сделано

Pipeline, который обходит узлы через bastion и переносит образы из GHCR в реестр РК; образ Keycloak требует своих
переменных (`KC_*`) в Lockbox и запуска с кластеризацией между узлами — проверить на STAGE. Образы скачиваются только
из реестра, к которому у узла есть доступ. Bastion-сервер Terraform не создаёт: только его security group.
