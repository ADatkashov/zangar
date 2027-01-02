# Self-managed GitLab

Готово к установке, **не установлен**: нужны серверы (COST_MODEL.md) и домен. GitHub остаётся источником истины;
фазы перехода и откат — `docs/ci-cd/GITLAB_MIGRATION.md` (ZANGAR-CICD).

## Состав

- Terraform `infrastructure/terraform/environments/kz-platform`: сервер 8/16 с отдельным диском и снапшотами, runners без
  публичных адресов, реестр образов, бакет копий (object lock). Отдельная VPC.
- `infrastructure/gitlab/server`: GitLab CE 19.7.0 (образ по digest), закрытие регистрации и 2FA, backup и restore.
- `infrastructure/gitlab/runner`: менеджер runner и генерация `config.toml` из шаблона ZANGAR-CICD.
- `infrastructure/gitlab/templates`: семейство Terraform.

## Сначала о выгоде

Репозиторий публичный, поэтому GitHub Actions сейчас бесплатны, а GitLab с одним runner стоит около 200 000 ₸ в месяц
и требует обслуживания. GitLab даёт контроль над кодом, CI и данными внутри РК. Решение о покупке — за владельцем.

## Издание

Free достаточно для старта. Только в Premium (29 USD за пользователя в месяц): merge trains, protected environments,
подтверждение деплоя, pull mirroring. На Free защита apply: защищённая ветка, защищённые переменные, ручной job,
переключатель `TF_APPLY_ENABLED`.

## Зеркало из GitHub (фаза 1)

Push с hosted runners GitHub не пройдёт через `allowed_cidrs` (их адреса меняются), поэтому `server/mirror.sh` на
стороне GitLab сам забирает ветки и теги (только исходящее соединение) по cron, например раз в 5 минут:
`SOURCE_URL=https://github.com/ADAtkashov/zangar.git TARGET_URL=<проект в GitLab> ./mirror.sh`. Доступ к GitLab —
project access token через git credential helper или deploy key, не в URL. Проект-зеркало: только этот токен может
писать в защищённые ветки, и ему разрешён force push. Пустой источник или источник, в `main` которого нет `main` зеркала, ничего не меняет. Проверено на локальных
bare-репозиториях.

## Установка (после одобрения бюджета)

1. `terraform apply` для `kz-platform` с `owner_approved_spend=true`; A-записи `hostname` и `registry.<hostname>`.
2. На сервере: скопировать `server/`, создать `.env` (`GITLAB_HOSTNAME`, `GITLAB_EXTERNAL_URL=https://…`,
   `GITLAB_REGISTRY_URL=https://registry.…`), `docker compose up -d`.
3. Дождаться ответа API, `docker compose exec -T gitlab gitlab-rails runner - < harden.rb`; сменить пароль root и
   включить 2FA.
4. Runner: создать в UI, токен положить в файл, `runner/configure.sh https://<hostname> token /etc/gitlab-runner 10.90.0.10`,
   `docker compose up -d` на runner-сервере.
5. Копии: `rclone` ставит cloud-init; для сервисного аккаунта `zangar-gitlab-backup` вручную выпустить статический
   ключ (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`). Cron ежедневно:
   `AGE_RECIPIENT=… BACKUP_S3_URI=s3://<бакет>/gitlab BACKUP_S3_ENDPOINT=https://storage.yandexcloud.kz ./backup.sh`.
   Бакет с object lock требует `Content-MD5`: rclone 1.60 отправляет его для файла и каждой части (проверено на
   локальной заглушке S3, не в облаке), регион по умолчанию `kz1`. Копии лежат на диске данных
   (`/srv/gitlab/encrypted-backups`), после успешной загрузки остаются три последние. Хватит ли для загрузки частями
   роли `kms.keys.encrypter`, проверить при первой загрузке.
6. Cloud Registry (`registry.yandexcloud.kz`; старый Container Registry провайдер закрывает, сроки и наличие
   Cloud Registry в регионе РК подтвердить у провайдера): статический или авторизованный ключ `zangar-image-pusher` — в protected-переменную CI; окружениям доступ на
   чтение даёт `puller_service_account_ids`.

## Обновление

Ежемесячный патч: копия → новый tag и digest в `server/compose.yaml` → `up -d`. Мажорные версии — только через
обязательные остановки из документации GitLab (следующая мажорная, 20.0, запланирована на май 2027).

## Проверено 2026-12-30 (одноразовые контейнеры, не облако)

- `server/compose.yaml` поднимает GitLab 19.7.0; `harden.rb` применяется.
- CI Lint сервера: `example.gitlab-ci.yml` и шаблон Terraform валидны (в примере предупреждение об устаревшем
  `retry: when: stuck_or_timeout_failure` — для ZANGAR-CICD).
- Runner по `configure.sh` выполнил pipeline: тесты выкладки прошли, в job нет capabilities, `NoNewPrivs=1`.
  Для стенда добавлены `network_mode` и `pull_policy=if-not-present`.
- `backup.sh` → новый пустой сервер → `restore.sh`: репозиторий, pipeline, токен и masked-переменная на месте,
  `gitlab:doctor:secrets` без ошибок. Сообщения `must be owner of extension` при restore ожидаемы.

Не проверено: HTTPS и ACME, registry, загрузка копий в S3, шаблон Terraform в реальном job, Flutter/Gradle jobs,
macOS runners, нагрузка.
