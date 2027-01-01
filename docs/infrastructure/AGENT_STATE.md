# Состояние агента ZANGAR-CLOUD

Постоянный идентификатор: **ZANGAR-CLOUD** (не менять). Роль: Cloud Infrastructure & Self-Managed GitLab DevOps.
Начинать каждый отчёт с идентификатора. Ветка: `claude/confident-heisenberg-tqfrmp`.

Слиты 2026-12-31: #1111 (`62e46506`), #1122 (`8112be88`), #1141 (`9f3f2053`, мониторинг), #1149 (`2b7eabf0`, TLS).
Оповещения: Telegram, дежурит владелец (решение 2026-12-31); узел и бюджет не выбраны (COST_MODEL.md).

## Запреты без разрешения владельца

Платные ресурсы, покупки, финансовые обязательства, production cutover, перенос реальных данных, отключение
существующей инфраструктуры (включая GitHub Actions).

## Решения

ADR-026 (proposed): регион в РК, Yandex Cloud kz1, Docker на instance groups, managed PostgreSQL, ALB как gateway,
отдельная VPC для GitLab, state в HCP Terraform (ADR-005). CDN и Redis не создаются (нет потребителя; CDN ждёт домен).

## Сделано и проверено локально (2026-12-30)

- Terraform: 4 корня проходят `validate`; `terraform test` 12/12 (mock-провайдер); Trivy HIGH/CRITICAL 0 (правил для
  Yandex у него мало). Реальный `plan` против облака не выполнялся: нет аккаунта.
- `infrastructure/deploy`: unit-тесты и прогон на настоящем Docker (релиз, сломанный релиз с автовозвратом, откат).
- GitLab: см. GITLAB.md, раздел «Проверено».
- Модель стоимости: COST_MODEL.md.

## Ожидает владельца

1. Провайдер и юридическая проверка локализации (ADR-026).
2. Бюджет: ~316 500 ₸/мес PROD (с узлом мониторинга); ~723 200 ₸/мес вместе со STAGE и GitLab.
3. Домен. 4. Аккаунт Yandex Cloud KZ. 5. Нужен ли GitLab сейчас (GitHub для публичного репозитория бесплатен).
6. Утверждение RPO/RTO и второй площадки. Также: где держать мониторинг и его бюджет; бот Telegram и значения в
   Lockbox (DEPLOYMENT.md, «Оповещения в Telegram»).
7. PROD-gate (ZANGAR-SECURITY): шифрование до узлов сделано в коде (DEPLOYMENT.md, «TLS до узлов»), но балансировщик
   Yandex по документации не проверяет сертификаты узлов. ZANGAR-SECURITY считает это допустимым остаточным риском, принять его должен владелец
   (`docs/security/PRODUCTION_READINESS.md`). Нужна также проверка в настоящем облаке.

## Зависимости

- ZANGAR-CICD: переход pipeline, предупреждение `retry: when` в `example.gitlab-ci.yml`, изменение `terraform.yml`.
- ZANGAR-DB: роли и grants на managed PostgreSQL Yandex, `btree_gist`, миграция данных и RPO/RTO.
- ZANGAR-SECURITY: review security groups, IAM, Lockbox, GitLab hardening, закон 94-V.
- ZANGAR-SRE: задача сбора `node-*` в `prometheus.yml`, алерты, пересылка логов (согласовано 2026-12-31).
- ZANGAR-SECURITY (ещё): клиент Keycloak `metrics-reader`, TLS на узлах приложений перед PROD.
- ZANGAR-QA: приёмка на STAGE, нагрузочный тест для capacity.

## Блокеры

Нет облачного аккаунта, бюджета и домена. Всё, что требует их, не выполнено и не проверено.

## DEV (Render + Neon), 2026-12-31

Задание ZANGAR-ORCHESTRATOR (слова владельца: сначала закончить DEV, PROD рано). Планы без применения: `dev`
(run 53016603874) и `identity-dev` с `create_render_free` (run 53017138864) — `No changes`. `identity-dev` без флагов
предлагал удалить сервис Keycloak (run 53016607014, остановлен защитой): исправлено в `terraform-plan.yml`, прогон из
`main` после слияния обязателен.

Ждёт владельца: `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` на Home Services DEV; провайдер и ключи хранилища фото (на
DEV выключено, вместе с ним lifecycle бакета). Мониторинг в DEV не размещён: нужен хост.

## Следующие шаги

Трассы и логи приложений на узел мониторинга (по запросу ZANGAR-SRE): код и локальная проверка есть, в облаке не
проверено, память агента не измерена (DEPLOYMENT.md, «Трассы и логи приложений»).

Без расходов: клиент метрик и `oauth2` вместе с ZANGAR-SRE и
ZANGAR-SECURITY (DEPLOYMENT.md, «Мониторинг»). Шаблоны
`release.gitlab-ci.yml` и `terraform.gitlab-ci.yml` прошли CI Lint одноразового GitLab 19.7.0 без предупреждений; как
настоящие jobs они не запускались. Остальное требует решений и расходов из раздела «Ожидает владельца», а job
выкладки ещё и отдельного runner с постоянным адресом.

## Независимый review PR #1111

Найденные дефекты исправлены: сеть менеджера runner; истекающий токен реестра; пустой узел после пересоздания; имена
ролей БД и порядок их создания; кластер Keycloak; доступ к реестру из других folder; `$` в секретах; отсутствие
bastion; копии GitLab на загрузочном диске и без identity; публичный маршрут flags для Control. Локально проверено:
скрипты (unit), кавычки секретов через Docker Compose 5.8.1, кластер двух узлов Keycloak 26.8.4. Замена узлов
группой, выдача прав в managed PostgreSQL и загрузка копий в облаке не проверены.

Второй review (2026-12-30) исправлен 2026-12-31: копии через rclone (`Content-MD5` для бакета с object lock),
таймауты ролей БД, схема Keycloak, Cloud Registry вместо закрываемого Container Registry, описания API не публичны,
повтор получения секретов при загрузке узла. Подтвердить у провайдера: Cloud Registry и его адрес в регионе РК.

## PR и тесты

PR: #1111, #1122, #1126, #1141, #1149. Тесты: `tests/test_infrastructure_deploy.py`, `tests/test_infrastructure_release.py`, `tests/test_infrastructure_cost.py`,
`tests/test_infrastructure_monitoring.py`,
`tests/test_infrastructure_tls.py`,
`tests/test_infrastructure_telemetry.py`,
`infrastructure/terraform/cloud/modules/*/tests`.

## platform-core на DEV (2027-01-01)

С разрешения владельца: план 53172008686, apply 53172147776 (`zangar-dev-platform-core`, free), Platform Core DB `rotate`
53172313706, deploy 53172605687; обычный план после этого без изменений (53172918206). Канал не включён.
Вне Terraform остаётся `zangar-control-dev` (сборка из ветки `deploy/control-dev`).
