# Текущая архитектура баз данных

Факты по коду и миграциям репозитория (2026-12-29). Целевая модель: `DOMAIN_OWNERSHIP.md` и ADR-024.
Перечень таблиц и связей: `TABLE_INVENTORY.md`, `DATABASE_ERD.md` (генерируются).

## Базы

| База | Владелец | Миграции | Таблиц | Состав |
|---|---|---|---|---|
| `zangar_home_services` | `services/home-services` | до V86 | 115 | всё домена Home Services плюс глобальные понятия |
| `zangar_beauty` | `services/beauty` | до V13 | 27 | домен Beauty |
| `zangar_feature_flags` | `services/feature-flags` (ADR-023) | V1 | 2 | флаги и их аудит |
| `keycloak` | Keycloak | только штатные | вне учёта | учётные записи, вход |

Счётчики без `flyway_schema_history` и партиций. `services/geography` (`zangar_geography`) только CI-фикстура.
Все доменные таблицы лежат в схеме `public`.

- `platform_db` не существует. Таблиц стран и регионов нет; город это `city.slug` (text), `city_id` нет.
- Шардирования, реестра шардов и маршрутизации по `(business_domain, city_id)` нет.
- Помесячное партиционирование по `created_at` вводят миграции Home Services V86 (`booking_event`,
  `control_audit_log`, `mkt_campaign_event`, `realtime_event`) и Beauty V13 (`appointment_event`,
  `control_audit_log`). Это состояние репозитория, а не подтверждение, что миграции где-то применены.
- Межбазовых FK и SQL-запросов между сервисами нет.

## Связи между сервисами

- Beauty вызывает feature-flags по HTTP (`HttpFeatureFlagProvider`).
- Все сервисы проверяют JWT Keycloak (`OIDC_ISSUER`). К Keycloak Admin API обращаются Home Services
  (`IdentityAdminConfig`) и Beauty (`KeycloakProRoleGranter`).
- Пользователь везде обозначается OIDC `subject` (text), без FK на общую таблицу.

## Где смешаны глобальное и доменное (Home Services)

- `partner`: реквизиты компании и профиль исполнителя услуг.
- `partner_member`: членство в компании, доменная роль и ссылка на `specialist`.
- `business_application`: регистрация компании и подключение к домену.
- `user_profile`, `user_address`, `user_avatar`, `city`, `vertical`, согласия на рассылки: общеплатформенные
  данные внутри доменной базы.
- `control_operator`, `notification_device`, `notification_preference` продублированы в Home Services и Beauty.

## Зависимости на уровне SQL и триггеров

Помимо FK, которые считает `DATABASE_ERD.md`, границы пересекают запросы и триггеры:

- `JOIN user_profile` с заказами и отзывами: пакеты `booking`, `orders`, `reviews`, `marketing`, `clients`,
  `catalog` (город зрителя).
- `JOIN control_operator`: `disputes`, `payments`.
- `notification_device` читают `NotificationOutboxRepository`, `PushRepository`, статистика настроек и
  триггеры постановки push в outbox.
- Триггеры `realtime_*` и `push_*` читают заказ, партнёра и специалиста в той же транзакции.
- Модуль `account` удаляет данные пользователя прямыми запросами по таблицам многих модулей.

## Глобальная уникальность, которая сейчас держится одной базой

- `specialist.subject`, `partner_member.subject` (обе базы), `pro_role_grant.subject`.
- `booking_request.order_number`, `appointment_request.appointment_number`, ключи идемпотентности.
- `payment_event.provider_event_id`, `payment_receipt (provider, kind, operation_ref)`, `mkt_promo_code.code`,
  `mkt_referral_code.code`.
- Exclusion-ограничения Beauty на пересечение записей клиента и мастера.
- Монотонные идентификаторы `booking_event.id`, `order_chat_message.seq`, курсоры уведомлений.
