# Состояние агента ZANGAR-CLOUD

Постоянный идентификатор: **ZANGAR-CLOUD** (не менять). Роль: Cloud Infrastructure & Self-Managed GitLab DevOps.
Начинать каждый отчёт с идентификатора. Ветка: `claude/confident-heisenberg-tqfrmp`.

## Запреты без разрешения владельца

Платные ресурсы, покупки, финансовые обязательства, production cutover, перенос реальных данных, отключение
существующей инфраструктуры (включая GitHub Actions).

## Решения

ADR-026 (proposed): регион в РК, Yandex Cloud kz1, Docker на instance groups, managed PostgreSQL, ALB как gateway,
отдельная VPC для GitLab, state в HCP Terraform (ADR-005). CDN и Redis не создаются (нет потребителя; CDN ждёт домен).

## Сделано и проверено локально (2026-12-30)

- Terraform: 4 корня проходят `validate`; `terraform test` 10/10 (mock-провайдер); Trivy HIGH/CRITICAL 0 (правил для
  Yandex у него мало). Реальный `plan` против облака не выполнялся: нет аккаунта.
- `infrastructure/deploy`: unit-тесты и прогон на настоящем Docker (релиз, сломанный релиз с автовозвратом, откат).
- GitLab: см. GITLAB.md, раздел «Проверено».
- Модель стоимости: COST_MODEL.md.

## Ожидает владельца

1. Провайдер и юридическая проверка локализации (ADR-026).
2. Бюджет: ~270 500 ₸/мес PROD; ~657 500 ₸/мес вместе со STAGE и GitLab.
3. Домен. 4. Аккаунт Yandex Cloud KZ. 5. Нужен ли GitLab сейчас (GitHub для публичного репозитория бесплатен).
6. Утверждение RPO/RTO и второй площадки.

## Зависимости

- ZANGAR-CICD: переход pipeline, предупреждение `retry: when` в `example.gitlab-ci.yml`, изменение `terraform.yml`.
- ZANGAR-DB: роли и grants на managed PostgreSQL Yandex, `btree_gist`, миграция данных и RPO/RTO.
- ZANGAR-SECURITY: review security groups, IAM, Lockbox, GitLab hardening, закон 94-V.
- ZANGAR-SRE: сбор метрик и логов с узлов (не настроен), алерты.
- ZANGAR-QA: приёмка на STAGE, нагрузочный тест для capacity.

## Блокеры

Нет облачного аккаунта, бюджета и домена. Всё, что требует их, не выполнено и не проверено.

## Следующие шаги без расходов

Pipeline выкладки по узлам и зеркалирование образов; проверка Keycloak из двух узлов локально; job шаблона Terraform
на GitLab; сбор метрик узлов вместе с ZANGAR-SRE.

## PR и тесты

PR: см. историю ветки. Тесты: `tests/test_infrastructure_deploy.py`, `tests/test_infrastructure_cost.py`,
`infrastructure/terraform/cloud/modules/*/tests`.
