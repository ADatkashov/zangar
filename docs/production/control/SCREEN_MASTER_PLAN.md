# Control — главный план экранов

Источник: `docs/control/CONTROL_AUDIT.csv` (117 позиций, проверено на b9164dc), `docs/control/CONTROL_IMPLEMENTATION_MATRIX.md`, `design/home-services/control/MANIFEST.tsv` (102 PNG). Порядок определён техническими зависимостями. Один PNG может покрывать несколько позиций; «нет PNG» означает, что отдельного референса нет и экран собирается по соседним и по канону sidebar/header из ref-001 (пробел зафиксирован, работа не блокируется).

## Батчи PR

| Батч | Содержимое | PR |
|---|---|---|
| B1 | P0 Auth: 001–005 | #741 (draft) |
| B2 | P1 Главная 006–008 + P2 Администраторы 102–108 (RBAC/аудит; миграции и права — отдельный малый PR) | — |
| B3 | P3 Заказы 036–048 | — |
| B4 | P4 Клиенты 009–014 | — |
| B5 | P5 Бизнес 015–025 | — |
| B6 | P6 Специалисты 026–035 | — |
| B7 | P7 Каталог 049–060 + География 097–101 (делится на два PR) | — |
| B8 | P8 Финансы 061–066 | — |
| B9 | P9 Споры/поддержка/отзывы 067–080 | — |
| B10 | P10 Маркетинг 081–087 | — |
| B11 | P11 Аналитика 088–096 | — |
| B12 | P12 Настройки 109–117 | — |

Процесс на каждый экран: [SCREEN_ACCEPTANCE_CRITERIA.md](SCREEN_ACCEPTANCE_CRITERIA.md). Текущая задача: [CURRENT_SCREEN.md](CURRENT_SCREEN.md). Фактические статусы: [SCREEN_STATUS_MATRIX.md](SCREEN_STATUS_MATRIX.md).


## P0 Вход и безопасность доступа

Keycloak/OIDC, роль control + audience; основа для всех экранов.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 001 | Вход | ref-034.png | `/` | GET /control/session + GET /oauth2/authorization/control + POST /logout · пробел: Требуется конфигурация confidential client zangar-control-web | PARTIALLY_IMPLEMENTED |
| 002 | Подтверждение входа (код) | ref-043.png | `/control/sign-in/confirm` | Keycloak (хостится вне приложения) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 003 | MFA enrollment (QR) | ref-040.png | `/control/sign-in/mfa-setup` | Keycloak TOTP enrollment · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 004 | Восстановление доступа | ref-003.png | `/control/recover` | Keycloak recovery · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 005 | Доступ запрещён | ref-055.png ; CTRL-002-access-denied.png | `/control/forbidden` | HTTP 403 · пробел: Нужен подтверждённый канал связи с администратором | DESIGN_MISMATCH |

## P1 Каркас: главная, центр событий

Зависит от P0; агрегаты по реальным данным заказов/споров.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 006 | Dashboard (главная панель) | ref-060.png ; ref-068.png | `/control/` | GET /api/v1/control/dashboard и списки control/* · пробел: География и топ городов | DESIGN_MISMATCH |
| 007 | Центр событий | ref-148.png | `/control/events` | нет (есть `/control/booking-requests/{id}/events` по заказу) · пробел: Центр событий | BACKEND_MISSING |
| 008 | Требуют внимания | ref-068.png | `/control/` (блок dashboard)` | частично (disputes/support списки) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |

## P2 Администраторы, роли, аудит

RBAC и audit log нужны до критических действий в остальных разделах.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 102 | Администраторы: список | ref-129.png ; ref-188.png | `/control/admins` | нет (Keycloak admin plane закрыт edge-secret) · пробел: Администраторы: список | BACKEND_MISSING |
| 103 | Администраторы: создание | ref-051.png | `/control/admins/new` | нет · пробел: Администраторы: создание | BACKEND_MISSING |
| 104 | Администраторы: профиль | ref-132.png ; ref-183.png | `/control/admins/{sub}` | нет · пробел: Администраторы: профиль | BACKEND_MISSING |
| 105 | Администраторы: роли и матрица доступа | ref-160.png | `/control/admins/roles` | нет (одна роль `control`) · пробел: Администраторы: роли и матрица доступа | BACKEND_MISSING |
| 106 | Администраторы: активные сессии | ref-104.png | `/control/admins/sessions` | нет · пробел: Администраторы: активные сессии | BACKEND_MISSING |
| 107 | Администраторы: журнал аудита | ref-186.png | `/control/admins/audit` | нет единого audit log (есть booking events) · пробел: Администраторы: журнал аудита | BACKEND_MISSING |
| 108 | Администраторы: события безопасности | ref-165.png | `/control/admins/security-events` | нет · пробел: Администраторы: события безопасности | BACKEND_MISSING |

## P3 Заказы

Ядро домена; зависит от booking API.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 036 | Заказы: мониторинг | ref-062.png ; ref-164.png | `/control/orders/monitoring` | `GET /control/booking-requests` · пробел: Уточнить | DESIGN_MISMATCH |
| 037 | Заказы: все заказы | ref-164.png | `/control/orders` | `GET /control/booking-requests` (+поля orderNumber/price/slotMinutes, API 1.57.0) · пробел: Уточнить | DESIGN_MISMATCH |
| 038 | Заказы: проблемные и просроченные | ref-004.png ; ref-100.png | `/control/orders/problems` | нет признака «проблемный» в API — фильтр клиентский по загруженному списку · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 039 | Заказы: карточка (обзор) | ref-016.png ; ref-101.png | `/control/orders/{id}` | `GET /control/booking-requests/{id}/events, photos, estimates` · пробел: Уточнить | DESIGN_MISMATCH |
| 040 | Заказы: история изменений | ref-101.png | `/control/orders/{id}/events` | `GET .../{id}/events` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 041 | Заказы: смета и дополнительные работы | ref-001.png ; ref-101.png | `/control/orders/{id}/estimate` | `GET /control/booking-requests/{id}/estimates` (добавлен, API 1.58.0, 226 ops) · пробел: Уточнить | DESIGN_MISMATCH |
| 042 | Заказы: исполнитель | ref-101.png | `/control/orders/{id}/specialist` | данные в составе заказа · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 043 | Заказы: фотоотчёт | ref-109.png ; ref-123.png | `/control/orders/{id}/photos` | `GET .../{id}/photos`, `.../photos/{photoId}/view` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 044 | Заказы: коммуникации | ref-101.png | `/control/orders/{id}/messages` | нет единого треда заказа для Control · пробел: Заказы: коммуникации | BACKEND_MISSING |
| 045 | Заказы: перенос даты и времени | ref-046.png | `/control/orders/{id}/reschedule` | нет control-action (перенос — Business) · пробел: Заказы: перенос даты и времени | BACKEND_MISSING |
| 046 | Заказы: отмена заказа | ref-147.png | `/control/orders/{id}/cancel` | нет control-action · пробел: Заказы: отмена заказа | BACKEND_MISSING |
| 047 | Заказы: карта активных заказов | ref-063.png | `/control/orders/map` | `GET /control/booking-requests` (координаты в составе заказа) · пробел: Уточнить | DESIGN_MISMATCH |
| 048 | Заказы: оплата по заказу | ref-101.png | `/control/orders/{id}/payment` | `GET /control/payments/{intentId}/settlement` + `paymentIntentId` в control-заказе (API 1.66.0) · пробел: Уточнить | DESIGN_MISMATCH |

## P4 Клиенты

Зависит от заказов, блокировки и аудита.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 009 | Клиенты: список | ref-130.png | `/control/clients` | GET /api/v1/control/clients/page и GET /api/v1/control/clients · пробел: Город, регистрация, блокировка и управление учётными записями Keycloak, экспорт | DESIGN_MISMATCH |
| 010 | Клиенты: карточка (обзор) | Нет отдельного PNG | `/control/clients/{id}` | нет · пробел: Клиенты: карточка (обзор) | BACKEND_MISSING |
| 011 | Клиенты: история заказов | Нет отдельного PNG | `/control/clients/{id}/orders` | нет привязки клиент→заказы в control API · пробел: Клиенты: история заказов | BACKEND_MISSING |
| 012 | Клиенты: адреса | Нет отдельного PNG | `/control/clients/{id}/addresses` | нет в control · пробел: Клиенты: адреса | BACKEND_MISSING |
| 013 | Клиенты: отзывы и жалобы | Нет отдельного PNG | `/control/clients/{id}/reviews` | нет · пробел: Клиенты: отзывы и жалобы | BACKEND_MISSING |
| 014 | Клиенты: блокировка/разблокировка | Нет отдельного PNG | `/control/clients/{id}` (modal)` | нет · пробел: Клиенты: блокировка/разблокировка | BACKEND_MISSING |

## P5 Бизнес

Заявки, верификация, статусы.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 015 | Бизнес: список компаний | Нет отдельного PNG | `/control/business` | `GET /control/partners` (+tradeName/city/phone/createdAt/счётчики, API 1.62.0) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 016 | Бизнес: заявки на подключение | Нет отдельного PNG | `/control/business/applications` | `/control/business-applications*` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 017 | Бизнес: заявка — документы и решение | Нет отдельного PNG | `/control/business/applications/{id}` | `.../decision`, `.../history`, `.../logo` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 018 | Бизнес: карточка компании | ref-039.png | `/control/business/{id}` | `GET /control/partners` (детали ограничены) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 019 | Бизнес: услуги компании | Нет отдельного PNG | `/control/business/{id}/services` | `GET /control/services` (все партнёры) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 020 | Бизнес: сотрудники | ref-039.png ; ref-061.png | `/control/business/{id}/employees` | `GET /control/partners/{id}/specialists` (частично) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 021 | Бизнес: специалисты компании | Нет отдельного PNG | `/control/business/{id}/specialists` | `GET /control/partners/{id}/specialists` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 022 | Бизнес: заказы компании | Нет отдельного PNG | `/control/business/{id}/orders` | GET /api/v1/control/order-history?partnerId=… · пробел: Период и агрегаты по выборке | PARTIALLY_IMPLEMENTED |
| 023 | Бизнес: финансы компании | Нет отдельного PNG | `/control/business/{id}/finance` | GET /api/v1/control/payments/payouts?partnerId=… и /payouts/{partnerId}/legs · пробел: Реестр банковских выплат и статусы переводов | PARTIALLY_IMPLEMENTED |
| 024 | Бизнес: рейтинг компании | Нет отдельного PNG | `/control/business/{id}/rating` | GET /api/v1/control/performance?partnerId={id} · пробел: Нет отдельного сравнения по филиалам | PARTIALLY_IMPLEMENTED |
| 025 | Бизнес: создание партнёра | CTRL-001-create-partner.png | `/control/business/new` | `POST /control/partners` (через onboarding) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |

## P6 Специалисты

Зависит от бизнеса.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 026 | Специалисты: список | ref-121.png | `/control/specialists` | `GET /control/specialists` (добавлен, API 1.64.0, 232 ops) · пробел: Уточнить | DESIGN_MISMATCH |
| 027 | Специалисты: заявки на подключение | ref-121.png | `/control/specialists/applications` | нет · пробел: Специалисты: заявки на подключение | BACKEND_MISSING |
| 028 | Специалисты: профиль | ref-025.png ; ref-142.png | `/control/specialists/{id}` | `GET /control/specialists` + per-partner список · пробел: Уточнить | DESIGN_MISMATCH |
| 029 | Специалисты: проверка документов | ref-053.png ; ref-083.png | `/control/specialists/{id}/verification` | `PUT /control/specialists/{id}/verification` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 030 | Специалисты: история заказов | ref-070.png ; ref-168.png | `/control/specialists/{id}/orders (путь в интерфейсе через профиль)` | GET /api/v1/control/order-history?specialistId=… · пробел: Период и агрегаты по выборке | PARTIALLY_IMPLEMENTED |
| 031 | Специалисты: рейтинг и показатели | ref-179.png | `/control/specialists/{id}/rating` | GET /api/v1/control/performance?specialistId={id} · пробел: Нет SLA и оснований для отнесения отмены к специалисту | PARTIALLY_IMPLEMENTED |
| 032 | Специалисты: услуги специалиста | ref-172.png | `/control/specialists/{id}/services` | нет · пробел: Специалисты: услуги специалиста | BACKEND_MISSING |
| 033 | Специалисты: привязка аккаунта Pro | ref-112.png | `/control/specialists/{id}/link` | `PUT /control/partners/{id}/specialists/{sid}/account` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 034 | Специалисты: блокировка и деактивация | ref-078.png | `/control/specialists/{id}` (danger zone)` | `PUT /control/specialists/{id}/restriction` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 035 | Специалисты: контроль доступности | Нет отдельного PNG | `/control/specialists/{id}/availability` | `GET /control/specialists/{id}/schedule` (добавлен, API 1.76.0, 242 ops) + `available` в списке · пробел: Уточнить | PARTIALLY_IMPLEMENTED |

## P7 Каталог и география

Категории, услуги, города.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 049 | Каталог: категории | ref-106.png | `/control/catalog/categories` | `GET/POST/PUT /control/categories` · пробел: Уточнить | DESIGN_MISMATCH |
| 050 | Каталог: подкатегории | ref-011.png | `/control/catalog/categories/{id}/subcategories` | подкатегории — те же categories (плоский список)* · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 051 | Каталог: создание категории | ref-194.png | `/control/catalog/categories/new` | `POST /control/categories` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 052 | Каталог: редактирование категории | ref-194.png | `/control/catalog/categories/{id}/edit` | `PUT /control/categories/{id}` + image endpoints · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 053 | Каталог: услуги | ref-106.png | `/control/catalog/services` | `GET /control/services` (+featured/createdAt, API 1.63.0) · пробел: Уточнить | DESIGN_MISMATCH |
| 054 | Каталог: создание услуги | ref-117.png | `/control/catalog/services/new` | создания услуги Control нет (услугу создаёт партнёр) · пробел: Каталог: создание услуги | BACKEND_MISSING |
| 055 | Каталог: редактирование услуги | ref-175.png ; ref-187.png | `/control/catalog/services/{id}/edit` | `activate/deactivate/featured` есть; полного PUT нет · пробел: Каталог: редактирование услуги | BACKEND_MISSING |
| 056 | Каталог: карточка услуги | Нет отдельного PNG | `/control/catalog/services/{id}` | есть в составе списка · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 057 | Каталог: управление изображениями | ref-095.png | `/control/catalog/services/{id}/images` | gallery — partner/manage; control image есть у категорий/баннеров · пробел: Уточнить | BLOCKED |
| 058 | Каталог: популярные и рекомендуемые | ref-045.png ; ref-106.png | `/control/catalog/featured` | `PUT /control/services/{id}/featured` (+поле featured в control-списке, API 1.63.0) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 059 | Каталог: доступность по городам | ref-027.png ; ref-102.png | `/control/catalog/cities` | `GET /cities?lang=` + `GET /control/services` (существующие) · пробел: Уточнить | DESIGN_MISMATCH |
| 060 | Каталог: атрибуты услуги | ref-117.png ; ref-175.png | `/control/catalog/services/{id}/attributes` | нет · пробел: Каталог: атрибуты услуги | BACKEND_MISSING |
| 097 | География: города | ref-182.png | `/control/geography/cities` | `GET /control/cities` (добавлен, API 1.72.0, 240 ops) · пробел: Уточнить | DESIGN_MISMATCH |
| 098 | География: настройки города | ref-182.png | `/control/geography/cities/{code}` | `PUT /control/cities/{slug}` (добавлен, API 1.73.0, 241 ops) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 099 | География: карта покрытия и зоны | ref-007.png | `/control/geography/zones` | нет зон в контракте · пробел: География: карта покрытия и зоны | BACKEND_MISSING |
| 100 | География: редактирование зоны | ref-149.png | `/control/geography/zones/{id}/edit` | нет · пробел: География: редактирование зоны | BACKEND_MISSING |
| 101 | География: районы и доступность | ref-091.png | `/control/geography/districts` | нет · пробел: География: районы и доступность | BACKEND_MISSING |

## P8 Финансы

Платежи, выплаты, возвраты; идемпотентность и аудит.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 061 | Финансы: платежи и транзакции | ref-096.png | `/control/finance/payments` | `GET /control/payments` (добавлен, API 1.67.0, 233 ops) · пробел: Уточнить | DESIGN_MISMATCH |
| 062 | Финансы: детали платежа | ref-031.png | `/control/finance/payments/{id}` | `GET /control/payments/{intentId}/settlement` (существующий) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 063 | Финансы: возвраты | ref-029.png | `/control/finance/refunds` | список по `refundedTenge>0`/статусам; действие `POST .../refund` существует · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 064 | Финансы: выплаты партнёрам | ref-018.png | `/control/finance/payouts` | `GET /control/payments/payouts` (добавлен, API 1.68.0, 235 ops) · пробел: Уточнить | DESIGN_MISMATCH |
| 065 | Финансы: детали выплаты | ref-033.png ; ref-143.png | `/control/finance/payouts/{id}` | GET /api/v1/control/payments/payouts?partnerId=… и /payouts/{partnerId}/legs · пробел: Реестр банковских выплат и статусы переводов | PARTIALLY_IMPLEMENTED |
| 066 | Финансы: отчёты и экспорт | ref-082.png | `/control/finance/reports` | `GET /control/payments` (существующий) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |

## P9 Споры, поддержка, отзывы

Зависит от заказов, финансов (возвраты).

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 067 | Споры: список | ref-181.png | `/control/disputes` | `GET /control/disputes` (все статусы + контекст заказа, API 1.59.0) · пробел: Уточнить | DESIGN_MISMATCH |
| 068 | Споры: карточка спора | ref-019.png | `/control/disputes/{id}` | `GET /control/disputes`, messages · пробел: Уточнить | DESIGN_MISMATCH |
| 069 | Споры: рассмотрение доказательств | ref-161.png | `/control/disputes/{id}/evidence` | `GET .../messages`, `.../photos/{photoId}/view` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 070 | Споры: принятие решения | ref-176.png | `/control/disputes/{id}/resolve` | `POST /control/disputes/{id}/resolve` · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 071 | Споры: история разрешённых | ref-127.png | `/control/disputes?status=resolved` | `GET /control/disputes` (сегменты по статусам) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 072 | Поддержка: обращения (список) | ref-177.png | `/control/support` | `GET /control/support-requests` (все статусы + контекст заказа, API 1.60.0) · пробел: Уточнить | DESIGN_MISMATCH |
| 073 | Поддержка: карточка обращения | ref-030.png | `/control/support/{id}` | `GET/POST .../messages`, `.../reply`, photos · пробел: Уточнить | DESIGN_MISMATCH |
| 074 | Поддержка: SLA и показатели | ref-190.png | `/control/support/sla` | нет SLA-полей в контракте · пробел: Поддержка: SLA и показатели | BACKEND_MISSING |
| 075 | Поддержка: назначение ответственного | ref-030.png | `/control/support/{id}/assign` | нет assignee в контракте · пробел: Поддержка: назначение ответственного | BACKEND_MISSING |
| 076 | Отзывы: все отзывы | ref-090.png | `/control/reviews` | GET /api/v1/control/reviews + /summary · пробел: Фильтр периода и агрегаты по периодам | PARTIALLY_IMPLEMENTED |
| 077 | Отзывы: модерация | ref-120.png | `/control/reviews/moderation` | PUT /api/v1/control/reviews/{id}/publication · пробел: Жалобы, причины и групповые решения | PARTIALLY_IMPLEMENTED |
| 078 | Отзывы: карточка отзыва | ref-125.png | `/control/reviews/{id}` | GET /api/v1/control/reviews/{id} + /photos/{photoId}/view · пробел: Ответы и правила изменения отзывов | PARTIALLY_IMPLEMENTED |
| 079 | Отзывы: жалобы на отзывы | ref-157.png | `/control/reviews/complaints` | нет · пробел: Отзывы: жалобы на отзывы | BACKEND_MISSING |
| 080 | Отзывы: аналитика рейтингов | ref-124.png | `/control/reviews/analytics` | нет · пробел: Отзывы: аналитика рейтингов | BACKEND_MISSING |

## P10 Маркетинг

Баннеры, промокоды, кампании.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 081 | Маркетинг: панель | ref-180.png | `/control/marketing` | нет · пробел: Маркетинг: панель | BACKEND_MISSING |
| 082 | Маркетинг: кампании | ref-137.png | `/control/marketing/campaigns` | нет · пробел: Маркетинг: кампании | BACKEND_MISSING |
| 083 | Маркетинг: баннеры | ref-166.png | `/control/marketing/banners` | `GET /control/banners` (добавлен, API 1.71.0, 239 ops) + существующий image upload · пробел: Уточнить | DESIGN_MISMATCH |
| 084 | Маркетинг: создание баннера | ref-074.png | `/control/marketing/banners/new` | `POST/PUT /control/banners` + двухшаговый image upload (существующий) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 085 | Маркетинг: промокоды | ref-193.png | `/control/marketing/promo-codes` | нет · пробел: Маркетинг: промокоды | BACKEND_MISSING |
| 086 | Маркетинг: создание промокода | ref-010.png | `/control/marketing/promo-codes/new` | нет · пробел: Маркетинг: создание промокода | BACKEND_MISSING |
| 087 | Маркетинг: уведомления и рассылки | ref-171.png | `/control/marketing/notifications` | уведомления — derived from events, рассылок нет · пробел: Маркетинг: уведомления и рассылки | BACKEND_MISSING |

## P11 Аналитика

Только реальные агрегаты; после источников данных.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 088 | Аналитика: общая | ref-128.png | `/control/analytics` | агрегаты по существующим спискам; `city`/`categoryId` в заказе (API 1.70.0) · пробел: Уточнить | DESIGN_MISMATCH |
| 089 | Аналитика: заказы | ref-163.png | `/control/analytics/orders` | те же списки · пробел: Уточнить | DESIGN_MISMATCH |
| 090 | Аналитика: клиенты | ref-134.png ; ref-067.png | `/control/analytics/clients` | `GET /control/clients` (существующий) · пробел: Уточнить | DESIGN_MISMATCH |
| 091 | Аналитика: бизнес | ref-085.png ; ref-156.png | `/control/analytics/business` | `GET /control/partners` + заказы (существующие) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 092 | Аналитика: специалисты | ref-006.png | `/control/analytics/specialists` | `GET /control/specialists` (существующий) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 093 | Аналитика: услуги и категории | ref-178.png | `/control/analytics/services` | `GET /control/services` + категории (существующие) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 094 | Аналитика: финансы | ref-082.png | `/control/analytics/finance` | платежи + выплаты (существующие) · пробел: Уточнить | DESIGN_MISMATCH |
| 095 | Аналитика: конверсия и удержание | ref-067.png | `/control/analytics/retention` | нет · пробел: Аналитика: конверсия и удержание | BACKEND_MISSING |
| 096 | Аналитика: отчёты и экспорт | ref-144.png | `/control/analytics/reports` | нет экспорта · пробел: Аналитика: отчёты и экспорт | BACKEND_MISSING |

## P12 Настройки платформы

Feature flags, интеграции, сервисы.

| № | Экран | Референс | Маршрут | API / пробелы API | Исходный статус |
|---|---|---|---|---|---|
| 109 | Настройки: системные | ref-192.png | `/control/settings` | нет (системные параметры); `/me/security/*` расширен на ROLE_control (API 1.75.0) · пробел: Уточнить | DESIGN_MISMATCH |
| 110 | Настройки: заказы | ref-170.png | `/control/settings/orders` | частично конфиг сервиса (env) · пробел: Уточнить | NOT_STARTED |
| 111 | Настройки: платежи | ref-029.png | `/control/settings/payments` | env (`ZANGAR_PAYMENTS_PROVIDER`/`_COMMISSION_BPS`) в `GET /control/system/status` (API 1.74.0) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 112 | Настройки: уведомления | ref-108.png ; ref-169.png | `/control/settings/notifications` | нет · пробел: Настройки: уведомления | BACKEND_MISSING |
| 113 | Настройки: feature flags | ref-092.png | `/control/settings/feature-flags` | есть fixture-сервис feature-flags (не production) · пробел: Уточнить | BLOCKED |
| 114 | Настройки: справочники | ref-133.png | `/control/settings/dictionaries` | `GET /cities?lang=` (существующий публичный словарь) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 115 | Настройки: интеграции | ref-173.png | `/control/settings/integrations` | нет · пробел: Настройки: интеграции | BACKEND_MISSING |
| 116 | Настройки: состояние сервисов | ref-139.png | `/control/settings/services` | `GET /control/system/status` (добавлен, API 1.69.0, 236 ops) · пробел: Уточнить | PARTIALLY_IMPLEMENTED |
| 117 | Настройки: техническое обслуживание | ref-080.png | `/control/settings/maintenance` | нет · пробел: Настройки: техническое обслуживание | BACKEND_MISSING |
