# Control — фактическая матрица статусов

Статусы — по `docs/control/CONTROL_AUDIT.csv` на b9164dc; ни один экран не имеет статуса DEV_VERIFIED или PRODUCTION_READY: DEV-проверки по этому пакету не проводились. Статус поднимается только с приложенным доказательством (снимок до/после, run id CI). Колонка «Доказательство» — путь к существующему снимку, не означает прохождения сравнения.

Статус KEYCLOAK_HOSTED: экран отрисовывает Keycloak (ADR-009, матрица §6.1), в приложении не реализуется; DEV-проверка темы Keycloak — отдельно, owner-gated инфраструктура.

Навигация: статус «Back» исправлен централизованно для всех секций (ControlShell._onBack, тесты `navigation_back_test.dart`); остальные пункты — открытые задачи в NAVIGATION_MAP.md. До их закрытия ни один экран не получает DEV_VERIFIED.

Шкала: NOT_STARTED · BACKEND_MISSING · DESIGN_MISMATCH · PARTIALLY_IMPLEMENTED · VISUAL_VERIFIED · DEV_VERIFIED · PRODUCTION_READY · BLOCKED.

| № | Экран | Раздел | Статус | Доказательство | PR |
|---|---|---|---|---|---|
| 001 | Вход | Auth | PARTIALLY_IMPLEMENTED | `design/verification/control/signin-001-before.png` → `signin-001-round2-after.png` (локальный headless-захват, 2 раунда); DEV: вход по телефону и коду прошёл на эмуляторе (run 50973836452, APK из run 50968194008), снимок `dev-50973836452-control-home.png`; статус не поднят: критерий навигации (п. 11) открыт | #741 |
| 002 | Подтверждение входа (код) | Auth | KEYCLOAK_HOSTED | — | — |
| 003 | MFA enrollment (QR) | Auth | KEYCLOAK_HOSTED | — | — |
| 004 | Восстановление доступа | Auth | KEYCLOAK_HOSTED | — | — |
| 005 | Доступ запрещён | Auth | PARTIALLY_IMPLEMENTED | `design/verification/control/access-denied-005-before.png` → `access-denied-005-round2-after.png` (локальный захват, 2 раунда); golden `docs/control/captures/ctrl-access-denied-light.png` обновлён; DEV не проверен | — |
| 006 | Dashboard (главная панель) | Главная | PARTIALLY_IMPLEMENTED | `design/verification/control/dev-51058475017-control-dashboard-insights.png` (DEV, 2 раунда; отклонения от ref-060 в CURRENT_SCREEN.md) | #776 #780 #805 |
| 007 | Центр событий | Главная | PARTIALLY_IMPLEMENTED | `design/verification/control/dev-51058475017-control-event-center.png` (DEV, 2 раунда; нет трендов/«Важно сейчас»/доната/системных событий — нет данных в API) | #784 #788 #805 |
| 008 | Требуют внимания | Главная | PARTIALLY_IMPLEMENTED | — | — |
| 009 | Клиенты: список | Клиенты | DESIGN_MISMATCH | docs/control/captures/ctrl-clients-light.png | — |
| 010 | Клиенты: карточка (обзор) | Клиенты | BLOCKED | — | — |
| 011 | Клиенты: история заказов | Клиенты | BLOCKED | — | — |
| 012 | Клиенты: адреса | Клиенты | BLOCKED | — | — |
| 013 | Клиенты: отзывы и жалобы | Клиенты | BLOCKED | — | — |
| 014 | Клиенты: блокировка/разблокировка | Клиенты | BLOCKED | — | — |
| 015 | Бизнес: список компаний | Бизнес | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-business-light.png | — |
| 016 | Бизнес: заявки на подключение | Бизнес | PARTIALLY_IMPLEMENTED | — | — |
| 017 | Бизнес: заявка — документы и решение | Бизнес | PARTIALLY_IMPLEMENTED | — | — |
| 018 | Бизнес: карточка компании | Бизнес | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-company-profile-light.png | — |
| 019 | Бизнес: услуги компании | Бизнес | PARTIALLY_IMPLEMENTED | — | — |
| 020 | Бизнес: сотрудники | Бизнес | PARTIALLY_IMPLEMENTED | — | — |
| 021 | Бизнес: специалисты компании | Бизнес | PARTIALLY_IMPLEMENTED | — | — |
| 022 | Бизнес: заказы компании | Бизнес | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-company-history-light.png | — |
| 023 | Бизнес: финансы компании | Бизнес | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-company-accrual-light.png | — |
| 024 | Бизнес: рейтинг компании | Бизнес | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-company-performance-light.png | — |
| 025 | Бизнес: создание партнёра | Бизнес | PARTIALLY_IMPLEMENTED | — | — |
| 026 | Специалисты: список | Специалисты | DESIGN_MISMATCH | docs/control/captures/ctrl-specialists-light.png | — |
| 027 | Специалисты: заявки на подключение | Специалисты | BACKEND_MISSING | — | — |
| 028 | Специалисты: профиль | Специалисты | DESIGN_MISMATCH | docs/control/captures/ctrl-specialist-detail-light.png | — |
| 029 | Специалисты: проверка документов | Специалисты | PARTIALLY_IMPLEMENTED | — | — |
| 030 | Специалисты: история заказов | Специалисты | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-specialist-history-all-light.png | — |
| 031 | Специалисты: рейтинг и показатели | Специалисты | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-specialist-performance-light.png | — |
| 032 | Специалисты: услуги специалиста | Специалисты | BACKEND_MISSING | — | — |
| 033 | Специалисты: привязка аккаунта Pro | Специалисты | PARTIALLY_IMPLEMENTED | — | — |
| 034 | Специалисты: блокировка и деактивация | Специалисты | PARTIALLY_IMPLEMENTED | — | — |
| 035 | Специалисты: контроль доступности | Специалисты | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-specialist-detail-light.png | — |
| 036 | Заказы: мониторинг | Заказы | DESIGN_MISMATCH | docs/control/captures/ctrl-orders-light.png | — |
| 037 | Заказы: все заказы | Заказы | DESIGN_MISMATCH | docs/control/captures/ctrl-orders-light.png | — |
| 038 | Заказы: проблемные и просроченные | Заказы | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-problems-light.png | — |
| 039 | Заказы: карточка (обзор) | Заказы | DESIGN_MISMATCH | docs/control/captures/ctrl-order-detail-light.png | — |
| 040 | Заказы: история изменений | Заказы | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-events-light.png | — |
| 041 | Заказы: смета и дополнительные работы | Заказы | DESIGN_MISMATCH | docs/control/captures/ctrl-order-estimate-light.png | — |
| 042 | Заказы: исполнитель | Заказы | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-assignee-light.png | — |
| 043 | Заказы: фотоотчёт | Заказы | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-photos-light.png | — |
| 044 | Заказы: коммуникации | Заказы | BACKEND_MISSING | — | — |
| 045 | Заказы: перенос даты и времени | Заказы | BACKEND_MISSING | — | — |
| 046 | Заказы: отмена заказа | Заказы | BACKEND_MISSING | — | — |
| 047 | Заказы: карта активных заказов | Заказы | DESIGN_MISMATCH | docs/control/captures/ctrl-orders-map-light.png | — |
| 048 | Заказы: оплата по заказу | Заказы | DESIGN_MISMATCH | docs/control/captures/ctrl-order-payment-light.png | — |
| 049 | Каталог: категории | Каталог | DESIGN_MISMATCH | docs/control/captures/ctrl-categories-light.png | — |
| 050 | Каталог: подкатегории | Каталог | PARTIALLY_IMPLEMENTED | — | — |
| 051 | Каталог: создание категории | Каталог | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-add-category-light.png | — |
| 052 | Каталог: редактирование категории | Каталог | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-edit-category-light.png | — |
| 053 | Каталог: услуги | Каталог | DESIGN_MISMATCH | docs/control/captures/ctrl-catalog-light.png | — |
| 054 | Каталог: создание услуги | Каталог | BACKEND_MISSING | — | — |
| 055 | Каталог: редактирование услуги | Каталог | BACKEND_MISSING | — | — |
| 056 | Каталог: карточка услуги | Каталог | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-service-light.png | — |
| 057 | Каталог: управление изображениями | Каталог | BLOCKED | — | — |
| 058 | Каталог: популярные и рекомендуемые | Каталог | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-featured-light.png | — |
| 059 | Каталог: доступность по городам | Каталог | DESIGN_MISMATCH | docs/control/captures/ctrl-catalog-cities-light.png | — |
| 060 | Каталог: атрибуты услуги | Каталог | BACKEND_MISSING | — | — |
| 061 | Финансы: платежи и транзакции | Финансы | DESIGN_MISMATCH | docs/control/captures/ctrl-finance-light.png | — |
| 062 | Финансы: детали платежа | Финансы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-payment-details-light.png | — |
| 063 | Финансы: возвраты | Финансы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-payment-refunds-light.png | — |
| 064 | Финансы: выплаты партнёрам | Финансы | DESIGN_MISMATCH | docs/control/captures/ctrl-finance-payouts-light.png | — |
| 065 | Финансы: детали выплаты | Финансы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-payout-details-light.png | — |
| 066 | Финансы: отчёты и экспорт | Финансы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-payment-export-light.png | — |
| 067 | Споры: список | Споры и поддержка | DESIGN_MISMATCH | docs/control/captures/ctrl-disputes-light.png | — |
| 068 | Споры: карточка спора | Споры и поддержка | DESIGN_MISMATCH | docs/control/captures/ctrl-dispute-detail-light.png | — |
| 069 | Споры: рассмотрение доказательств | Споры и поддержка | PARTIALLY_IMPLEMENTED | — | — |
| 070 | Споры: принятие решения | Споры и поддержка | PARTIALLY_IMPLEMENTED | — | — |
| 071 | Споры: история разрешённых | Споры и поддержка | PARTIALLY_IMPLEMENTED | — | — |
| 072 | Поддержка: обращения (список) | Споры и поддержка | DESIGN_MISMATCH | docs/control/captures/ctrl-support-light.png | — |
| 073 | Поддержка: карточка обращения | Споры и поддержка | DESIGN_MISMATCH | docs/control/captures/ctrl-support-ticket-light.png | — |
| 074 | Поддержка: SLA и показатели | Споры и поддержка | BACKEND_MISSING | — | — |
| 075 | Поддержка: назначение ответственного | Споры и поддержка | BACKEND_MISSING | — | — |
| 076 | Отзывы: все отзывы | Отзывы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-reviews-light.png | — |
| 077 | Отзывы: модерация | Отзывы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-reviews-pending-light.png | — |
| 078 | Отзывы: карточка отзыва | Отзывы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-review-detail-light.png | — |
| 079 | Отзывы: жалобы на отзывы | Отзывы | BACKEND_MISSING | — | — |
| 080 | Отзывы: аналитика рейтингов | Отзывы | BACKEND_MISSING | — | — |
| 081 | Маркетинг: панель | Маркетинг | BACKEND_MISSING | — | — |
| 082 | Маркетинг: кампании | Маркетинг | BACKEND_MISSING | — | — |
| 083 | Маркетинг: баннеры | Маркетинг | DESIGN_MISMATCH | docs/control/captures/ctrl-marketing-light.png | — |
| 084 | Маркетинг: создание баннера | Маркетинг | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-banner-light.png | — |
| 085 | Маркетинг: промокоды | Маркетинг | BACKEND_MISSING | — | — |
| 086 | Маркетинг: создание промокода | Маркетинг | BACKEND_MISSING | — | — |
| 087 | Маркетинг: уведомления и рассылки | Маркетинг | BACKEND_MISSING | — | — |
| 088 | Аналитика: общая | Аналитика | DESIGN_MISMATCH | docs/control/captures/ctrl-analytics-light.png | — |
| 089 | Аналитика: заказы | Аналитика | DESIGN_MISMATCH | docs/control/captures/ctrl-analytics-light.png | — |
| 090 | Аналитика: клиенты | Аналитика | DESIGN_MISMATCH | docs/control/captures/ctrl-analytics-clients-light.png | — |
| 091 | Аналитика: бизнес | Аналитика | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-analytics-business-light.png | — |
| 092 | Аналитика: специалисты | Аналитика | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-analytics-specialists-light.png | — |
| 093 | Аналитика: услуги и категории | Аналитика | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-analytics-services-light.png | — |
| 094 | Аналитика: финансы | Аналитика | DESIGN_MISMATCH | docs/control/captures/ctrl-analytics-finance-light.png | — |
| 095 | Аналитика: конверсия и удержание | Аналитика | BACKEND_MISSING | — | — |
| 096 | Аналитика: отчёты и экспорт | Аналитика | BACKEND_MISSING | — | — |
| 097 | География: города | География | DESIGN_MISMATCH | docs/control/captures/ctrl-geography-light.png | — |
| 098 | География: настройки города | География | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-city-light.png | — |
| 099 | География: карта покрытия и зоны | География | BACKEND_MISSING | — | — |
| 100 | География: редактирование зоны | География | BACKEND_MISSING | — | — |
| 101 | География: районы и доступность | География | BACKEND_MISSING | — | — |
| 102 | Администраторы: список | Администраторы | BLOCKED | docs/control/captures/ctrl-admins-light.png | — |
| 103 | Администраторы: создание | Администраторы | BLOCKED | — | — |
| 104 | Администраторы: профиль | Администраторы | BLOCKED | — | — |
| 105 | Администраторы: роли и матрица доступа | Администраторы | BLOCKED | — | — |
| 106 | Администраторы: активные сессии | Администраторы | BLOCKED | — | — |
| 107 | Администраторы: журнал аудита | Администраторы | BLOCKED | — | — |
| 108 | Администраторы: события безопасности | Администраторы | BLOCKED | — | — |
| 109 | Настройки: системные | Настройки | DESIGN_MISMATCH | docs/control/captures/ctrl-settings-light.png | — |
| 110 | Настройки: заказы | Настройки | NOT_STARTED | — | — |
| 111 | Настройки: платежи | Настройки | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-set-system-card-light.png | — |
| 112 | Настройки: уведомления | Настройки | BACKEND_MISSING | — | — |
| 113 | Настройки: feature flags | Настройки | BLOCKED | — | — |
| 114 | Настройки: справочники | Настройки | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-set-city-almaty-light.png | — |
| 115 | Настройки: интеграции | Настройки | BACKEND_MISSING | — | — |
| 116 | Настройки: состояние сервисов | Настройки | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-set-system-card-light.png | — |
| 117 | Настройки: техническое обслуживание | Настройки | BACKEND_MISSING | — | — |
