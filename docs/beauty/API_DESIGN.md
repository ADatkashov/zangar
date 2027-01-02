# Beauty: дизайн API

Основание: контроллеры `services/beauty` на `main` `7ebecaf`, контракт `services/beauty/api/openapi.yaml` (title `ZANGAR Beauty API`, version `0.8.0`).

## 0. Соответствие OpenAPI и кода

Совпадает: 103 операции в контракте и в коде. Проверяется `ContractDriftTest` (набор путей и методов) и `ContractSchemaTest` (поля и типы DTO, query-параметры); оба прошли в локальном прогоне 133/133.
Не покрыто этими тестами: коды ошибок, роли, заголовки (`Idempotency-Key`), значения enum, ограничения полей.

## 1. Общие правила

- JWT RS256 (Keycloak), роли из claim `roles`: consumer, business, pro, control. Анонимно только `GET /api/v1/public/**`, health и (настраиваемо) `/v3/api-docs` (`security/SecurityConfig.java:47-54`).
- `/api/v1/control/**` дополнительно требует audience `zangar-control-api` и активного оператора с permission (ADR-016).
- `/api/v1/partner/**` за флагом `beauty.partner_cabinet` (ADR-023), fail closed: 403 `feature_disabled`.
- Арендатор выводится из subject токена, не из параметров.
- Ошибка: `{code, message, correlationId, timestamp}`.
- `?expectedVersion` на действиях записи необязателен; 409 `stale_version`, 409 `invalid_state`.

## 2. Существующие endpoints

### Public (без аккаунта)

| Метод и путь | Параметры |
|---|---|
| GET `/api/v1/public/categories` | `lang` |
| GET `/api/v1/public/salons` | `city` (по умолчанию almaty), `categoryId`, `query`, `sort=rating/name/distance`, `lat`, `lon`, `availableToday`, `page`, `size<=50` |
| GET `/api/v1/public/salons/{id}` | `lang`; расписание, галерея, услуги, мастера |
| GET `/api/v1/public/salons/{id}/reviews` | только опубликованные |

Слоты гостю недоступны (401).

### Любая роль

GET `/api/v1/catalog/categories`, `/api/v1/catalog/services` (`city, lang, query, categoryId, page, size`), `/api/v1/catalog/services/{id}`, `/api/v1/catalog/services/{id}/slots?date&specialistId&serviceIds`.

### Client (consumer)

| Endpoint | Заметки |
|---|---|
| POST `/api/v1/consumer/appointments` | `Idempotency-Key` 8..64; `{serviceId или serviceIds[1..10], specialistId?, slotStart}`; 201; 409 `slot_taken`, `consumer_time_conflict`; 422 `idempotency_key_reused`, `services_from_different_salons`, `visit_too_long` |
| GET `/api/v1/consumer/appointments`, `/{id}` | `status`, `lang`; список без пагинации, до 200 |
| POST `/{id}/cancel` `{reason?}`, `/{id}/reschedule` `{slotStart}` | смена мастера при переносе невозможна |
| POST `/{id}/confirm-completion`; GET/POST `/{id}/review` | |
| GET/PUT `/{id}/payment` `{method}`, POST `/{id}/payment/claim` | direct, ADR-019 |
| GET `/api/v1/consumer/favorites/salons`, PUT/DELETE `/{id}` | |
| GET `/api/v1/me/notifications`, POST `/read` | |

### Business (business)

| Группа | Endpoints |
|---|---|
| Профиль | GET/PUT `/api/v1/partner/me`; POST `/partner/logo`, `/logo/confirm` |
| Расписание | GET/PUT `/partner/schedule` (до 7 интервалов) |
| Услуги | GET/POST `/partner/services`, PUT `/{id}`; GET/POST `/{id}/gallery`, POST `/gallery/confirm`, DELETE `/gallery/{imageId}` |
| Мастера | GET/POST `/partner/specialists`, PUT `/{id}`, `/{id}/availability`, POST/DELETE `/{id}/invite`, DELETE `/{id}/account`, POST `/{id}/photo`, `/photo/confirm`; GET/POST `/{id}/time-off`, DELETE `/time-off/{timeOffId}` |
| Записи | GET `/partner/appointments` (`status`), `/{id}`, `/{id}/review`; POST `confirm{specialistId?}`, `decline`, `assign{specialistId}`, `cancel`, `start`, `complete`, `no-show`, `reschedule{slotStart,specialistId?}` |
| Оплата | GET `/{id}/payment`, POST `/payment/confirm{amountTenge,method?}` (403 `self_confirmation`, 409 `amount_mismatch`), `/payment/reject{reason}` |
| Прочее | GET `/partner/reviews`; GET `/partner/notifications`, POST `/read` |

Нет: создания записи администратором, финансовых отчетов, управления сотрудниками кабинета, самостоятельной регистрации салона.

### Pro (pro)

POST `/api/v1/pro/invite/accept{code}` (consumer или pro); GET `/pro/me`; PUT `/pro/availability`; GET `/pro/appointments`, `/{id}`; POST `accept`, `decline`, `start`, `complete`; GET `/pro/reviews`; GET `/pro/notifications`, POST `/read`. Своим отсутствием мастер не управляет.

### Общие уведомления (consumer, business, pro)

PUT/DELETE `/api/v1/notifications/devices`; GET/PUT `/api/v1/notifications/preferences?app=`.

### Control (control)

| Endpoint | Permission |
|---|---|
| GET `/control/me` | роль control |
| GET/POST `/control/admins`, PUT `/{subject}/role`, POST `/{subject}/deactivate`, `/activate` | ADMINS_MANAGE |
| GET `/control/audit-log` | AUDIT_READ |
| GET/POST `/control/partners`, GET `/{id}` | POST - CATALOG_WRITE; единственный способ завести салон |
| GET `/control/appointments`, `/{id}`, `/control/reviews` | ORDERS_READ |
| PUT `/control/reviews/{id}/publication{published}` | CATALOG_WRITE |
| POST `/control/{partners, specialists, services}/{id}/suspend{reason}`, `/restore` | CATALOG_WRITE |
| GET `/control/summary?from&to&city` | ANALYTICS_READ, до 366 дней |

## 3. Исправления существующего поведения (до расширений)

| Что | Изменение |
|---|---|
| Availability мастера | PUT availability(false) при живых записях: 409 `has_active_bookings` (или явный `reassign`) |
| Расписание | PUT `/partner/schedule` под salon lock; 409 `schedule_conflicts_bookings` со списком `appointmentId` |
| start/complete | 409 `too_early`, если до `slot_start` больше допустимого окна |
| Списки | keyset-пагинация `?cursor&limit&from&to`, ответ `{items,nextCursor}`; новая форма ответа - через новый параметр или путь, чтобы не ломать клиентов |
| Ошибки ввода | 400 `validation_failed` для битого JSON и отсутствующего параметра |
| Маркер прочтения | разделить по приложению (контракт не меняется) |
| Оплата `from` | согласование итоговой суммы (см. ниже) |

## 4. Предлагаемые endpoints

Общее для новых мутаций: создающие операции принимают `Idempotency-Key` (8..64; повтор с тем же телом возвращает тот же ресурс, другое тело - 422 `idempotency_key_reused`); изменяющие - обязательный `expectedVersion` (409 `stale_version`); списки - `cursor`, `limit`.

### Public / Client

| Endpoint | Request -> Response | Ошибки |
|---|---|---|
| GET `/public/salons/{id}/slots?date&serviceIds&specialistId` | `[{start,end,available}]`; с rate limit | 422 `invalid_slot`, `specialist_not_found` |
| GET `/public/salons/{id}/specialists?serviceIds` | `[{id,name,photoUrl,rating,priceTenge,durationMinutes,nextSlot}]` | |
| GET `/public/specialists/{id}/portfolio` | `{items:[{id,imageUrl,caption,serviceId}],nextCursor}` | 404 |
| GET `/public/salons?radiusMeters&bbox` | расширение поиска | 400 |
| POST `/consumer/slot-holds` (Idempotency-Key) | `{serviceIds,specialistId?,slotStart}` -> 201 `{holdId,expiresAt,priceSnapshot}` | 409 `slot_taken`, `hold_limit` |
| DELETE `/consumer/slot-holds/{id}` | 204 | |
| POST `/consumer/appointments` + `holdId?`, `addonIds?`, `promoCode?` | аддитивно | 410 `hold_expired`; 422 `promo_not_applicable` |
| POST `/consumer/appointments/{id}/reschedule` + `specialistId?` | аддитивно | |
| GET `/consumer/appointments/{id}/repeat-draft` | `{serviceIds,specialistId,unavailable:[]}`; запись затем обычным POST с `sourceAppointmentId` | 404 |
| GET `/consumer/appointments/{id}/cancellation-policy` | `{cancellable,until,fee}` | 409 `cancel_window_closed` на cancel |
| POST `/consumer/appointments/{id}/amendments/{aid}/accept`, `/reject` | `?expectedVersion` | 409 `invalid_state` |
| GET/POST `/consumer/appointments/{id}/messages` | `{clientMessageId,text<=1000}` (идемпотентно по `clientMessageId`) | 409 `chat_closed`, 429 |
| POST `/consumer/appointments/{id}/disputes` (Idempotency-Key) | `{kind,text}` -> `{id,status,version}` | 409 `dispute_exists` |

### Business

| Endpoint | Request -> Response | Ошибки |
|---|---|---|
| GET `/partner/branches`, POST `/partner/branches` | сеть и филиалы; выбранный филиал - заголовок/параметр, проверяемый по membership (без него - текущий единственный) | 403 `branch_forbidden` |
| GET/POST/DELETE `/partner/members`, POST `/partner/members/invite` | `{role,branchIds}` | 409 `last_owner`; 403 `role_forbidden` |
| GET/PUT `/partner/specialists/{id}/shifts`, `/partner/schedule/exceptions` | `{intervals:[{weekday,start,end}]}` + `expectedVersion` | 409 `schedule_conflicts_bookings` |
| PUT `/partner/specialists/{id}/services` | `[{serviceId,priceTenge?,durationMinutes?}]` | 422 `service_not_found` |
| GET/POST/PUT `/partner/resources`; PUT `/partner/services/{id}/resources` | `{kind,name,active}` | 409 `resource_in_use` |
| GET/POST/PUT `/partner/services/{id}/addons`; `/partner/service-groups` | | |
| GET/POST/DELETE `/partner/specialists/{id}/portfolio` + `/confirm` | двухшаговая загрузка как у фото | 503 `storage_not_configured` |
| POST `/partner/appointments` (Idempotency-Key) | запись администратором: `{serviceIds,specialistId,slotStart,client:{name,phone}}` | 409 `slot_taken`; требует решения по PII |
| GET `/partner/calendar?from&to&specialistId` | записи, отсутствия, ресурсы | 400 при диапазоне > 62 дней |
| POST `/partner/appointments/{id}/amendments` | `{amountDeltaTenge,reason}` | 409 `invalid_state` |
| GET `/partner/clients`, `/{id}` | CRM, только с согласием | 403 |
| GET/PUT `/partner/booking-policy` | `{minLeadMinutes,cancelWindowMinutes,pendingTtlMinutes}` | |
| GET/POST/PUT `/partner/promotions` | скидки салона | 409 `promo_overlap` |
| GET `/partner/reports/finance?from&to&groupBy=day,specialist,service` | `{gross,paid,unpaid,commission,items[]}`; только OWNER, MANAGER read | 400, 403 |
| GET `/partner/reports/load?from&to` | `{specialistId,availableMinutes,bookedMinutes,utilization}` | |

### Pro

GET/POST/DELETE `/pro/time-off` (`{startsAt,endsAt,reason}`, 409 `has_active_bookings`); GET `/pro/schedule`; GET/POST `/pro/portfolio`; GET/POST `/pro/appointments/{id}/messages`; GET `/pro/earnings?from&to` (только если салон разрешил; комиссию партнера не показывать, ADR-013).

### Control

GET/PUT `/control/disputes[/{id}]` (`{status,resolution,expectedVersion}`); GET/PUT `/control/portfolio/{id}/publication`; PUT `/control/specialists/{id}/verification`; GET/POST `/control/organizations`; GET/PUT `/control/commission-policies` (вместе с online checkout, ADR-013); GET `/control/appointments/{id}/messages` (только при споре, чтение в audit log); GET/PUT `/control/categories`.

## 5. Совместимость

- Изменения аддитивные; новые статусы (`expired`, `held`) выпускать только после того, как приложения терпят неизвестный статус.
- Счетчик операций в `ContractDriftTest` (`hasSize(103)`) менять вместе с контрактом; это точка конфликтов между параллельными PR.
