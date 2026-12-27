# ZANGAR Pro - screen master plan

Source of truth for the screen-by-screen production programme (started 2026-12-21). Sequence follows the product flow: entry and access states, home, orders, order lifecycle, estimate, photos, completion, schedule, reviews and disputes, profile and settings, support, system states. Screens 1-88 are the numbering of `design/home-services/pro/IMPLEMENTATION_STATUS.md`; reference images are the owner WhatsApp JPEGs under `design/home-services/pro/` (the five legacy `PRO-00x.png` files are superseded).

Rules over references (AGENTS.md, ADR-009): OTP is 6 digits from the Keycloak challenge; bottom navigation is four tabs; Pro never receives consumer name/phone; no earnings/payouts/wallet/order search in MVP; order statuses follow the backend state machine.

Parallel work: Client programme PR #739 (`docs/production/client/`); Business and Control owned by other agents - not touched here.

## Delivery process (changed 2026-12-21)

One PR per functional section (5-10 screens), not per screen. Per screen: full loop (reference, before, discrepancies, implement incl. backend, two compare rounds, local analyze + tests), **one commit**, matrix row updated with evidence. No CI/APK per screen. At the end of a section: sync with `main` (merge, check other agents' PRs and Flyway numbers), run the full local checks, open the PR, pass CodeRabbit and required CI, merge when green per repo rules, verify on DEV. DEV APK only under the release gates. Security, shared-API and database changes that are critical go to separate small PRs. Required CI is never weakened or skipped. Keep PRs small enough to review.

| Section | Screens | PR |
|---|---|---|
| A Entry and access | 1-9 (splash, phone sign-in, OTP, registration, waiting, linked, not linked, restricted, deactivated) | #742 (draft, screen 1 done) |
| B Home and availability | 10-15 | - |
| C Orders list and details | 16-25 | - |
| D Route and visit lifecycle | 26-34 | - |
| E Problems and reschedule | 35-37 | - |
| F Estimate | 38-45 | - |
| G Photos | 46-52 | - |
| H Completion | 53-55 | - |
| I Schedule and availability | 56-60 | - |
| J Reviews, rating, disputes | 61-65 | - |
| K Profile and settings | 66-75 | - |
| L Support and sign-out | 76-80 | - |
| M System states | 81-88 | - |

| # | Screen | Reference | Flutter route / state | API | Backend work | Prior status (carried over, not re-verified) |
|---|---|---|---|---|---|---|
| 1 | Splash Screen | `WhatsApp Image 2026-12-12 at 22.22.27 (3).jpeg` | SplashScreen (существ.) | существующие | existing API | DESIGN_LOCAL_VERIFIED |
| 2 | Вход по номеру телефона | `WhatsApp Image 2026-12-12 at 22.22.27 (1).jpeg` | SignInScreen (существ.) | существующие | existing API | DESIGN_IN_PROGRESS |
| 3 | Подтверждение шестизначного SMS-кода | `WhatsApp Image 2026-12-12 at 22.22.27 (2).jpeg` | phone_signin OTP 6 цифр (существ.) | существующие | existing API | DESIGN_IN_PROGRESS |
| 4 | Регистрация профиля мастера | `—` | состояние sign-in (аккаунт создаётся Keycloak) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 5 | Ожидание подключения к компании | `WhatsApp Image 2026-12-12 at 22.22.26.jpeg` | state: not-linked + ожидание (новый) | 403 not_a_specialist | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 6 | Мастер успешно подключён к компании | `WhatsApp Image 2026-12-12 at 22.22.27.jpeg` | state после линка: баннер/дашборд (новый) | GET /pro/me | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 7 | Аккаунт не привязан к компании | `WhatsApp Image 2026-12-12 at 22.22.27 (4).jpeg` | state: not-linked (существ. ZStateView) | 403 not_a_specialist | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 8 | Доступ к аккаунту ограничен | `WhatsApp Image 2026-12-12 at 22.22.28 (1).jpeg` | state: restricted (новый, код доступа) | — | existing API | DESIGN_VERIFIED |
| 9 | Мастер деактивирован компанией | `WhatsApp Image 2026-12-12 at 22.22.28.jpeg` | state: specialist_deactivated (новый) | 403 specialist_deactivated | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 10 | Dashboard мастера | `WhatsApp Image 2026-12-12 at 22.22.29 (1).jpeg` | Tab Главная (новый DashboardScreen) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 11 | Сводка заказов за сегодня | `WhatsApp Image 2026-12-12 at 22.22.29 (4).jpeg` | блок сводки Dashboard (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 12 | Переключение статуса доступности | `WhatsApp Image 2026-12-12 at 22.22.30.jpeg` | switch доступности Dashboard (новый) | PUT /pro/availability | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 13 | Мастер недоступен для новых заказов | `WhatsApp Image 2026-12-12 at 22.22.29.jpeg` | state доступности Dashboard (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 14 | Новый назначенный заказ — уведомление | `WhatsApp Image 2026-12-12 at 22.22.29 (2).jpeg` | баннер нового заказа Dashboard (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 15 | Центр уведомлений | `WhatsApp Image 2026-12-12 at 22.22.29 (3).jpeg` | NotificationsScreen route из шапки (существ. view) | GET /pro/notifications | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 16 | Все заказы | `WhatsApp Image 2026-12-12 at 22.22.30 (4).jpeg` | Tab Заказы сегмент Все (новый) | GET /pro/jobs | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 17 | Новые назначенные заказы | `WhatsApp Image 2026-12-12 at 22.22.31.jpeg` | сегмент Новые (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 18 | Активные заказы | `WhatsApp Image 2026-12-12 at 22.22.30 (3).jpeg` | сегмент Активные (JobsScreen существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 19 | История заказов | `WhatsApp Image 2026-12-12 at 22.22.31 (1).jpeg` | сегмент История (JobsScreen существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 20 | Фильтрация заказов | `WhatsApp Image 2026-12-12 at 22.22.30 (1).jpeg` | BottomSheet фильтра (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 21 | Детали нового заказа | `WhatsApp Image 2026-12-12 at 22.22.30 (2).jpeg` | JobScreen assigned (существ.) | существующие | existing API | DESIGN_LOCAL_VERIFIED |
| 22 | Подтверждение назначения | `WhatsApp Image 2026-12-12 at 22.22.31 (4).jpeg` | диалог подтверждения accept (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 23 | Отказ от назначения | `WhatsApp Image 2026-12-12 at 22.22.31 (3).jpeg` | полноэкранный `_DeclineScreen` (волна 8) | `POST /pro/jobs/{id}/decline` + `ProDeclineRequest` (API 1.57.0) | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 24 | Детали активного заказа | `WhatsApp Image 2026-12-12 at 22.22.32.jpeg` | JobScreen (существ.) | существующие | existing API | DESIGN_VERIFIED |
| 25 | Отменённый заказ | `WhatsApp Image 2026-12-12 at 22.22.31 (2).jpeg` | JobScreen cancelled (новый; статус в списке) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 26 | Адрес клиента на карте | `WhatsApp Image 2026-12-12 at 22.22.32 (1).jpeg` | карта адреса (новый, flutter_map как в Client) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 27 | Маршрут до клиента | `WhatsApp Image 2026-12-12 at 22.22.32 (3).jpeg` | JobMapScreen: карта + маршрут SDK + чип расстояния + карточка заказа + «Начать маршрут» | device GPS + KUNDE Maps routing | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 28 | Подтверждение выезда | `WhatsApp Image 2026-12-12 at 22.22.32 (4).jpeg` | диалог подтверждения depart (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 29 | Статус «В пути» | `WhatsApp Image 2026-12-12 at 22.22.33 (3).jpeg` | JobScreen en_route (существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 30 | Подтверждение прибытия | `WhatsApp Image 2026-12-12 at 22.22.33.jpeg` | диалог подтверждения arrive (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 31 | Статус «На месте» | `WhatsApp Image 2026-12-12 at 22.22.33 (4).jpeg` | JobScreen arrived (существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 32 | Начало выполнения работ | `WhatsApp Image 2026-12-12 at 22.22.33 (2).jpeg` | диалог подтверждения start (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 33 | Статус «В работе» | `WhatsApp Image 2026-12-12 at 22.22.32 (2).jpeg` | JobScreen in_progress (существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 34 | Информация о клиенте и связь с ним | `WhatsApp Image 2026-12-12 at 22.22.33 (1).jpeg` | карточка клиента в JobScreen (новый, без телефона/имени) | POST /pro/jobs/{id}/call (API 1.50.0) | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 35 | Возникла проблема при выполнении заказа | `WhatsApp Image 2026-12-12 at 22.22.34 (1).jpeg` | sheet проблемы POST /pro/jobs/{id}/problem (новый) | POST /pro/jobs/{id}/problem | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 36 | Запрос переноса даты и времени | `WhatsApp Image 2026-12-12 at 22.22.33 (5).jpeg` | sheet запроса переноса (новый) | POST /pro/jobs/{id}/reschedule-request | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 37 | Результат рассмотрения запроса на перенос | `WhatsApp Image 2026-12-12 at 22.22.34.jpeg` | детали обращения поддержки (новый) | GET /pro/support-requests/{id} + сообщения | existing API (see matrix) | DESIGN_IN_PROGRESS |
| 38 | Создание сметы | `WhatsApp Image 2026-12-12 at 22.22.34 (3).jpeg` | EstimateEditor screen (новый) | POST /pro/jobs/{id}/estimates (lines) | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 39 | Добавление позиции в смету | `WhatsApp Image 2026-12-12 at 22.22.34 (2).jpeg` | строка редактора сметы (новый) | — | existing API | DESIGN_IN_PROGRESS |
| 40 | Редактирование позиции сметы | `WhatsApp Image 2026-12-12 at 22.22.35.jpeg` | редактирование строки (новый) | — | existing API | DESIGN_IN_PROGRESS |
| 41 | Предварительный просмотр сметы | `WhatsApp Image 2026-12-12 at 22.22.35 (2).jpeg` | preview сметы в редакторе (новый) | — | existing API | DESIGN_IN_PROGRESS |
| 42 | Отправка сметы клиенту | `WhatsApp Image 2026-12-12 at 22.22.35 (1).jpeg` | отправка из редактора (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 43 | Ожидание согласования сметы | `WhatsApp Image 2026-12-12 at 22.22.34 (4).jpeg` | бейдж proposed в JobScreen (существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 44 | Смета согласована | `WhatsApp Image 2026-12-12 at 22.22.35 (4).jpeg` | бейдж approved (существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 45 | Смета отклонена — редактирование | `WhatsApp Image 2026-12-12 at 22.22.35 (3).jpeg` | новая смета после rejected (новый явный CTA) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 46 | Фото до начала работ | `WhatsApp Image 2026-12-12 at 22.22.36 (4).jpeg` | PhotosSection before (существ.) | существующие | existing API | DESIGN_IN_PROGRESS |
| 47 | Камера — фотографирование результата | `WhatsApp Image 2026-12-12 at 22.22.36.jpeg` | image_picker camera (существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 48 | Выбор фотографий из галереи | `WhatsApp Image 2026-12-12 at 22.22.36 (1).jpeg` | image_picker gallery (существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 49 | Предварительный просмотр фотографии | `WhatsApp Image 2026-12-12 at 22.22.36 (2).jpeg` | preview фото (существ.) | существующие | existing API | DESIGN_IN_PROGRESS |
| 50 | Загрузка фотографий | `WhatsApp Image 2026-12-12 at 22.22.36 (5).jpeg` | прогресс загрузки (существ.) | существующие | existing API | DESIGN_IN_PROGRESS |
| 51 | Ошибка загрузки фотографии | `WhatsApp Image 2026-12-12 at 22.22.36 (3).jpeg` | ошибка+retry фото (существ.) | существующие | existing API | DESIGN_IN_PROGRESS |
| 52 | Фото после выполнения работ | `WhatsApp Image 2026-12-12 at 22.22.37 (3).jpeg` | PhotosSection after (существ.) | существующие | existing API | DESIGN_IN_PROGRESS |
| 53 | Итоговый отчёт о выполненной работе | `WhatsApp Image 2026-12-12 at 22.22.37.jpeg` | итоговая сводка перед complete (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 54 | Подтверждение завершения заказа | `WhatsApp Image 2026-12-12 at 22.22.37 (2).jpeg` | диалог подтверждения complete (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 55 | Заказ успешно завершён | `WhatsApp Image 2026-12-12 at 22.22.37 (1).jpeg` | экран успеха после complete (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 56 | Календарь заказов | `WhatsApp Image 2026-12-12 at 22.22.38 (3).jpeg` | Tab Расписание: месяц (новый) | — | existing API | DESIGN_IN_PROGRESS |
| 57 | Расписание на день | `WhatsApp Image 2026-12-12 at 22.22.38 (4).jpeg` | Tab Расписание: день (новый) | — | existing API | DESIGN_IN_PROGRESS |
| 58 | Расписание на неделю | `WhatsApp Image 2026-12-12 at 22.22.39.jpeg` | Tab Расписание: неделя (новый) | — | existing API | DESIGN_IN_PROGRESS |
| 59 | Мой рабочий график | `WhatsApp Image 2026-12-12 at 22.22.39 (1).jpeg` | экран графика компании read-only (новый) | — | existing API | DESIGN_IN_PROGRESS |
| 60 | Управление доступностью | `WhatsApp Image 2026-12-12 at 22.22.38 (2).jpeg` | экран доступности (новый, API готов) | — | existing API | DESIGN_IN_PROGRESS |
| 61 | Отзывы клиентов | `WhatsApp Image 2026-12-12 at 22.22.40 (3).jpeg` | ReviewsScreen (новый) | GET /pro/reviews | existing API (see matrix) | DESIGN_IN_PROGRESS |
| 62 | Детали отзыва | `WhatsApp Image 2026-12-12 at 22.22.39 (3).jpeg` | детали отзыва (новый) | — | existing API | IMPLEMENTED (no visual evidence recorded) |
| 63 | Рейтинг мастера | `WhatsApp Image 2026-12-12 at 22.22.40 (1).jpeg` | блок рейтинга в профиле/me (новый) | GET /pro/me (published rating) | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 64 | Список споров по моим заказам | `WhatsApp Image 2026-12-12 at 22.22.40 (2).jpeg` | DisputesScreen (новый) | GET /pro/disputes | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 65 | Детали спора | `WhatsApp Image 2026-12-12 at 22.22.40.jpeg` | детали спора+сообщения (новый) | GET/POST /pro/disputes/{id}/messages | existing API (see matrix) | IMPLEMENTED (no visual evidence recorded) |
| 66 | Профиль мастера | `WhatsApp Image 2026-12-12 at 22.22.40 (5).jpeg` | Tab Профиль (расширение существ.) | — | existing API | DESIGN_VERIFIED |
| 67 | Редактирование личных данных | `WhatsApp Image 2026-12-12 at 22.22.41 (2).jpeg` | экран личных данных read-only (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 68 | Информация о компании | `WhatsApp Image 2026-12-12 at 22.22.41 (4).jpeg` | экран компании из /pro/me (новый) | GET /pro/me | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 69 | Моя специализация | `WhatsApp Image 2026-12-12 at 22.22.41 (3).jpeg` | экран специализации read-only (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 70 | Настройки приложения | `WhatsApp Image 2026-12-12 at 22.22.42.jpeg` | секция настроек профиля (существ. частично) | — | existing API | DESIGN_IN_PROGRESS |
| 71 | Выбор языка | `WhatsApp Image 2026-12-12 at 22.22.42 (1).jpeg` | выбор языка (существ. сегменты) | существующие | existing API | DESIGN_IN_PROGRESS |
| 72 | Выбор темы | `WhatsApp Image 2026-12-12 at 22.22.42 (3).jpeg` | выбор темы (существ. сегменты) | существующие | existing API | DESIGN_IN_PROGRESS |
| 73 | Безопасность аккаунта | `WhatsApp Image 2026-12-12 at 22.22.41.jpeg` | экран безопасности (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 74 | Управление Passkey | `WhatsApp Image 2026-12-12 at 22.22.42 (4).jpeg` | экран Passkey (новый) | — | existing API | DESIGN_IN_PROGRESS |
| 75 | Активные устройства | `WhatsApp Image 2026-12-12 at 22.22.43 (1).jpeg` | экран активных устройств (новый) | — | existing API | DESIGN_IN_PROGRESS |
| 76 | Помощь и поддержка | `WhatsApp Image 2026-12-12 at 22.22.41 (1).jpeg` | экран помощи (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 77 | Создание обращения | `WhatsApp Image 2026-12-12 at 22.22.42 (5).jpeg` | создание обращения (новый) | PUT /pro/support-requests/{id} | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 78 | Мои обращения | `WhatsApp Image 2026-12-12 at 22.22.43.jpeg` | список обращений (новый) | GET /pro/support-requests | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 79 | Детали обращения | `WhatsApp Image 2026-12-12 at 22.22.43 (4).jpeg` | детали обращения+сообщения (новый) | GET /pro/support-requests/{id}/messages | existing API (see matrix) | DESIGN_LOCAL_VERIFIED |
| 80 | Подтверждение выхода из аккаунта | `WhatsApp Image 2026-12-12 at 22.22.43 (5).jpeg` | диалог подтверждения выхода (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 81 | Нет назначенных заказов | `WhatsApp Image 2026-12-12 at 22.22.44 (5).jpeg` | empty state сегмента Новые (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 82 | Нет активных заказов | `WhatsApp Image 2026-12-12 at 22.22.44 (2).jpeg` | empty state Активные (существ.) | существующие | existing API | DESIGN_LOCAL_VERIFIED |
| 83 | История заказов пуста | `WhatsApp Image 2026-12-12 at 22.22.44 (3).jpeg` | empty state История (существ.) | существующие | existing API | DESIGN_LOCAL_VERIFIED |
| 84 | Нет уведомлений | `WhatsApp Image 2026-12-12 at 22.22.44 (4).jpeg` | empty notifications (существ.) | существующие | existing API | IMPLEMENTED (no visual evidence recorded) |
| 85 | Нет отзывов | `WhatsApp Image 2026-12-12 at 22.22.44.jpeg` | empty отзывов (новый) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 86 | Нет подключения к интернету | `WhatsApp Image 2026-12-12 at 22.22.44 (1).jpeg` | offline state (ZOfflineState, новый в местах) | — | existing API | DESIGN_LOCAL_VERIFIED |
| 87 | Ошибка сервера | `WhatsApp Image 2026-12-12 at 22.22.44 (7).jpeg` | error state (существ.) | существующие | existing API | DESIGN_LOCAL_VERIFIED |
| 88 | Skeleton UI | `WhatsApp Image 2026-12-12 at 22.22.44 (6).jpeg` | ZSkeleton (существ.) | существующие | existing API | DESIGN_LOCAL_VERIFIED |
