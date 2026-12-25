# Control — фактическая матрица статусов

Статусы — по `docs/control/CONTROL_AUDIT.csv` на b9164dc; ни один экран не имеет статуса DEV_VERIFIED или PRODUCTION_READY: полное сравнение с референсами на DEV не завершено. 2026-12-24: разделы сняты на DEV (run 51520168657). Статус поднимается только с приложенным доказательством (снимок до/после, run id CI). Колонка «Доказательство» — путь к существующему снимку, не означает прохождения сравнения.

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
| 010 | Клиенты: карточка (обзор) | Клиенты | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 011 | Клиенты: история заказов | Клиенты | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 012 | Клиенты: адреса | Клиенты | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 013 | Клиенты: отзывы и жалобы | Клиенты | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 014 | Клиенты: блокировка/разблокировка | Клиенты | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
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
| 027 | Специалисты: заявки на подключение | Специалисты | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-specialists.png` (не обязательно этот экран) | — |
| 028 | Специалисты: профиль | Специалисты | DESIGN_MISMATCH | docs/control/captures/ctrl-specialist-detail-light.png | — |
| 029 | Специалисты: проверка документов | Специалисты | PARTIALLY_IMPLEMENTED | — | — |
| 030 | Специалисты: история заказов | Специалисты | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-specialist-history-all-light.png | — |
| 031 | Специалисты: рейтинг и показатели | Специалисты | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-specialist-performance-light.png | — |
| 032 | Специалисты: услуги специалиста | Специалисты | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-specialists.png` (не обязательно этот экран) | — |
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
| 044 | Заказы: коммуникации | Заказы | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 045 | Заказы: перенос даты и времени | Заказы | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 046 | Заказы: отмена заказа | Заказы | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 047 | Заказы: карта активных заказов | Заказы | DESIGN_MISMATCH | docs/control/captures/ctrl-orders-map-light.png | — |
| 048 | Заказы: оплата по заказу | Заказы | DESIGN_MISMATCH | docs/control/captures/ctrl-order-payment-light.png | — |
| 049 | Каталог: категории | Каталог | DESIGN_MISMATCH | docs/control/captures/ctrl-categories-light.png | — |
| 050 | Каталог: подкатегории | Каталог | PARTIALLY_IMPLEMENTED | — | — |
| 051 | Каталог: создание категории | Каталог | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-add-category-light.png | — |
| 052 | Каталог: редактирование категории | Каталог | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-edit-category-light.png | — |
| 053 | Каталог: услуги | Каталог | DESIGN_MISMATCH | docs/control/captures/ctrl-catalog-light.png | — |
| 054 | Каталог: создание услуги | Каталог | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 055 | Каталог: редактирование услуги | Каталог | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 056 | Каталог: карточка услуги | Каталог | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-service-light.png | — |
| 057 | Каталог: управление изображениями | Каталог | BLOCKED | — | — |
| 058 | Каталог: популярные и рекомендуемые | Каталог | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-featured-light.png | — |
| 059 | Каталог: доступность по городам | Каталог | DESIGN_MISMATCH | docs/control/captures/ctrl-catalog-cities-light.png | — |
| 060 | Каталог: атрибуты услуги | Каталог | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 061 | Финансы: платежи и транзакции | Финансы | PARTIALLY_IMPLEMENTED | `design/verification/control/fin-list-061-before.png` → `design/verification/control/fin-list-061-round2-after.png` (локальный захват, 2 раунда). Отклонения: нет вкладок «Все транзакции/Комиссии» и дельт KPI (нет данных в API), чекбоксов и сортировки (нет массовых действий и сортировки на сервере), кнопки «Фильтры» (фильтры видны в карточке), имени клиента (не раскрывается). DEV: телефонный захват после #928 — прогон `51670670798` (APK `51668051870`), раздел открывается с реальными данными DEV; широкий макет на DEV не снимался | — |
| 062 | Финансы: детали платежа | Финансы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-payment-details-light.png | — |
| 063 | Финансы: возвраты | Финансы | PARTIALLY_IMPLEMENTED | `design/verification/control/fin-refunds-063-before.png` → `design/verification/control/fin-refunds-063-round2-after.png` (локальный захват, 2 раунда). Отклонения: ref-029 по содержимому — настройки платежей (111), своего референса у возвратов нет; таблица по образцу 061. DEV после правок не проверен | — |
| 064 | Финансы: выплаты партнёрам | Финансы | PARTIALLY_IMPLEMENTED | `design/verification/control/fin-payouts-064-before.png` → `design/verification/control/fin-payouts-064-round2-after.png` (локальный захват, 2 раунда). Отклонения: нет № выплаты, реквизитов, статусов и «Создать выплату» (сервис хранит только начисления). DEV после правок не проверен | — |
| 065 | Финансы: детали выплаты | Финансы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-payout-details-light.png | — |
| 066 | Финансы: отчёты и экспорт | Финансы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-payment-export-light.png | — |
| 067 | Споры: список | Споры и поддержка | PARTIALLY_IMPLEMENTED | `design/verification/control/dsp-list-067-before.png` → `design/verification/control/dsp-list-067-round2-after.png` (локальный захват, 2 раунда). Отклонения: нет клиента (не раскрывается), срока решения в строке очереди, KPI «Просрочено», фильтра «Город», «Создать спор»; экспорт стоит в строке фильтров. Сумма заказа из строки очереди показана (`design/verification/control/dsp-list-067-sum-after.png`). DEV: телефонный захват после #928 — прогон `51670670798` (APK `51668051870`), раздел открывается с реальными данными DEV; сумма в телефонной карточке — прогон `51726712425`; широкий макет на DEV не снимался | — |
| 068 | Споры: карточка спора | Споры и поддержка | DESIGN_MISMATCH | docs/control/captures/ctrl-dispute-detail-light.png | — |
| 069 | Споры: рассмотрение доказательств | Споры и поддержка | PARTIALLY_IMPLEMENTED | — | — |
| 070 | Споры: принятие решения | Споры и поддержка | PARTIALLY_IMPLEMENTED | — | — |
| 071 | Споры: история разрешённых | Споры и поддержка | PARTIALLY_IMPLEMENTED | — | — |
| 072 | Поддержка: обращения (список) | Споры и поддержка | DESIGN_MISMATCH | docs/control/captures/ctrl-support-light.png | — |
| 073 | Поддержка: карточка обращения | Споры и поддержка | DESIGN_MISMATCH | docs/control/captures/ctrl-support-ticket-light.png | — |
| 074 | Поддержка: SLA и показатели | Споры и поддержка | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 075 | Поддержка: назначение ответственного | Споры и поддержка | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 076 | Отзывы: все отзывы | Отзывы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-reviews-light.png | — |
| 077 | Отзывы: модерация | Отзывы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-reviews-pending-light.png | — |
| 078 | Отзывы: карточка отзыва | Отзывы | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-review-detail-light.png | — |
| 079 | Отзывы: жалобы на отзывы | Отзывы | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-reviews.png` (не обязательно этот экран) | — |
| 080 | Отзывы: аналитика рейтингов | Отзывы | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-reviews.png` (не обязательно этот экран) | — |
| 081 | Маркетинг: панель | Маркетинг | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-marketing.png` (не обязательно этот экран) | — |
| 082 | Маркетинг: кампании | Маркетинг | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-marketing.png` (не обязательно этот экран) | — |
| 083 | Маркетинг: баннеры | Маркетинг | DESIGN_MISMATCH | docs/control/captures/ctrl-marketing-light.png | — |
| 084 | Маркетинг: создание баннера | Маркетинг | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-banner-light.png | — |
| 085 | Маркетинг: промокоды | Маркетинг | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-marketing.png` (не обязательно этот экран) | — |
| 086 | Маркетинг: создание промокода | Маркетинг | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-marketing.png` (не обязательно этот экран) | — |
| 087 | Маркетинг: уведомления и рассылки | Маркетинг | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-marketing.png` (не обязательно этот экран) | — |
| 088 | Аналитика: общая | Аналитика | DESIGN_MISMATCH | docs/control/captures/ctrl-analytics-light.png | — |
| 089 | Аналитика: заказы | Аналитика | DESIGN_MISMATCH | docs/control/captures/ctrl-analytics-light.png | — |
| 090 | Аналитика: клиенты | Аналитика | DESIGN_MISMATCH | docs/control/captures/ctrl-analytics-clients-light.png | — |
| 091 | Аналитика: бизнес | Аналитика | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-analytics-business-light.png | — |
| 092 | Аналитика: специалисты | Аналитика | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-analytics-specialists-light.png | — |
| 093 | Аналитика: услуги и категории | Аналитика | PARTIALLY_IMPLEMENTED | docs/control/captures/ctrl-analytics-services-light.png | — |
| 094 | Аналитика: финансы | Аналитика | DESIGN_MISMATCH | docs/control/captures/ctrl-analytics-finance-light.png | — |
| 095 | Аналитика: конверсия и удержание | Аналитика | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-analytics.png` (не обязательно этот экран) | — |
| 096 | Аналитика: отчёты и экспорт | Аналитика | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-analytics.png` (не обязательно этот экран) | — |
| 097 | География: города | География | DESIGN_MISMATCH | docs/control/captures/ctrl-geography-light.png | — |
| 098 | География: настройки города | География | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-city-light.png | — |
| 099 | География: карта покрытия и зоны | География | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено | — |
| 100 | География: редактирование зоны | География | PARTIALLY_IMPLEMENTED | экран подключён; роль на DEV выдана 2026-12-24, этот экран на DEV не открывался | — |
| 101 | География: районы и доступность | География | PARTIALLY_IMPLEMENTED | экран подключён; роль на DEV выдана 2026-12-24, этот экран на DEV не открывался | — |
| 102 | Администраторы: список | Администраторы | PARTIALLY_IMPLEMENTED | `design/verification/control/admins-list-102-before.png` → `design/verification/control/admins-list-102-round2-after.png` (локальный захват, 2 раунда). Отклонения: e-mail и последней активности (сервис не хранит), чекбоксов (нет массовых действий); экспорт CSV добавлен (`admins-list-102-export-after.png`, `OperatorAdminsApiTest`). DEV: телефонный захват после #928 — прогон `51670670798` (APK `51668051870`), раздел открывается с реальными данными DEV; кнопка «Экспорт» видна в прогоне `51722702549` (само скачивание на DEV не проверялось); широкий макет на DEV не снимался | — |
| 103 | Администраторы: создание | Администраторы | PARTIALLY_IMPLEMENTED | экран подключён; роль на DEV выдана 2026-12-24, этот экран на DEV не открывался | — |
| 104 | Администраторы: профиль | Администраторы | PARTIALLY_IMPLEMENTED | экран подключён; роль на DEV выдана 2026-12-24, этот экран на DEV не открывался | — |
| 105 | Администраторы: роли и матрица доступа | Администраторы | PARTIALLY_IMPLEMENTED | экран подключён; роль на DEV выдана 2026-12-24, этот экран на DEV не открывался | — |
| 106 | Администраторы: активные сессии | Администраторы | BLOCKED | — | — |
| 107 | Администраторы: журнал аудита | Администраторы | PARTIALLY_IMPLEMENTED | экран подключён; роль на DEV выдана 2026-12-24, этот экран на DEV не открывался | — |
| 108 | Администраторы: события безопасности | Администраторы | BLOCKED | — | — |
| 109 | Настройки: системные | Настройки | DESIGN_MISMATCH | docs/control/captures/ctrl-settings-light.png | — |
| 110 | Настройки: заказы | Настройки | NOT_STARTED | — | — |
| 111 | Настройки: платежи | Настройки | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-set-system-card-light.png | — |
| 112 | Настройки: уведомления | Настройки | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-notification-channels.png` (не обязательно этот экран) | — |
| 113 | Настройки: feature flags | Настройки | BLOCKED | — | — |
| 114 | Настройки: справочники | Настройки | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-set-city-almaty-light.png | — |
| 115 | Настройки: интеграции | Настройки | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-integrations.png` (не обязательно этот экран) | — |
| 116 | Настройки: состояние сервисов | Настройки | PARTIALLY_IMPLEMENTED | control-widget-audit/ctrl-audit-set-system-card-light.png | — |
| 117 | Настройки: техническое обслуживание | Настройки | PARTIALLY_IMPLEMENTED | экран подключён к backend; полное сравнение с референсом на DEV не завершено; снимок раздела `design/verification/control/dev-51520168657-maintenance.png` (не обязательно этот экран) | — |
