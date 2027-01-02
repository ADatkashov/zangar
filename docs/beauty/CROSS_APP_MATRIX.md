# Beauty: кросс-приложенческая матрица

Основа: чтение кода на `dd2b56af` (apps/zangar_{client,business,pro,control}, packages/zangar_beauty_api, services/beauty, `openapi.yaml`).

- **VERIFIED (тест)** - функция есть в коде и покрыта названным виджет- или юнит-тестом на фейковом бэкенде. В этом аудите тесты и сборки не запускались; визуальное соответствие и проверка на устройстве здесь не утверждаются.
- **IMPLEMENTED** - есть в коде, теста именно этого потока не найдено.
- **PARTIAL**, **NOT IMPLEMENTED**, **BLOCKED** (нет API в Beauty). MOCK ONLY-потоков не найдено.
- Владельцы: CLIENT, BUSINESS, PRO, CONTROL - агенты приложений ZANGAR-*; BE - бэкенд (ZANGAR-BEAUTY).

## Client (`apps/zangar_client/lib/beauty/`)

| Поток | Статус | Доказательство | Пробел: приоритет, владелец |
|---|---|---|---|
| Переключение направления | VERIFIED (`Beauty needs both the server and the build`, `a server that has the direction switched off hides it`) | `beauty_module.dart`, `beauty_store.dart` | P2 CLIENT: если `/public/status` отвечает 503 `direction_unavailable`, остаётся начальное `enabled=true` |
| Каталог, фильтры, поиск | VERIFIED (`catalog: categories, search, filters...`, `nearby sends the position...`) | `catalog_screen.dart`, `catalog_controller.dart` | - |
| Поиск мастера | PARTIAL | `query` на сервере ищет по имени мастера, но выдаёт только салоны (`SalonRepository`) | P3 BE: отдельной выдачи мастеров нет |
| Профиль салона, маршрут | IMPLEMENTED | `salon_screen.dart`, `salon_header.dart` (`salon-route`) | P2 BE: в API нет телефона и описания салона |
| Портфолио | PARTIAL | `SalonGallery` показывает общую галерею из фото услуг | P2 BE: нет портфолио мастера |
| Дата и время | VERIFIED (`a full day offers the nearest free one...`, `a guest sees real free times...`) | `slot_picker.dart` | - |
| Запись на несколько услуг | VERIFIED (`book several services with a chosen master...`, `a taken slot returns...`) | `booking_draft.dart`, `confirm_screen.dart` (Idempotency-Key, до 10 услуг) | - |
| Мои записи, перенос, отмена | VERIFIED (`reschedule keeps the services and specialist`, `the cancellation window decides...`, `older visits are read page by page...`) | `appointment_actions.dart`, `reschedule_screen.dart` | - |
| Оплата в салоне | VERIFIED (`after the visit: confirm, pay the salon directly and review`) | `payment_section.dart` | - |
| Избранное | VERIFIED (`favourites, notifications and the invite code`) | `favorites_view.dart` | - |
| Отзывы | VERIFIED (тот же тест оплаты и отзыва) | `review_screen.dart`, `salon_tabs.dart` | - |
| Лента и push | PARTIAL; повтор регистрации VERIFIED (`push_fan_out_test.dart`) | `push_fan_out.dart`, `BeautyModule.openPush` | **P1 BE+CLIENT: push Beauty только Android** (`DeviceService` требует `platform=android`); iOS push не получает |
| Deep links (App Links) | NOT IMPLEMENTED | `app.dart`: ссылка даёт `PushMessage` без `domain`, в Beauty не попадает | P2 CLIENT |
| Скрыть контакты, код приглашения | VERIFIED (`a full day... contacts can be hidden`, тест приглашения) | `hide_contact_row.dart`, `invite_screen.dart` | - |

## Business (`apps/zangar_business/lib/beauty/`)

| Поток | Статус | Доказательство | Пробел: приоритет, владелец |
|---|---|---|---|
| Вход в кабинет Beauty | PARTIAL; VERIFIED (`a salon-only owner lands in Beauty without a switcher`) | `beauty_workspace.dart`, `zangar_workspaces/membership.dart` | **P1 BUSINESS**, см. «Несовпадения» п.1 |
| Профиль салона | PARTIAL; VERIFIED (`salon, hours and reviews save and read...`) | `salon_screen.dart`, `salon_form.dart`, `media/logo_card.dart` | P2 BUSINESS: нельзя задать координаты (без них салон не участвует в сортировке «рядом») |
| Филиалы | BLOCKED | только `/partner/me` - один салон; CRUD филиалов нет | P1 BE (нужно решение владельца по объёму запуска) |
| Сотрудники кабинета и роли | BLOCKED | нет partner-эндпоинтов участников | P2 BE |
| Прайс-лист | VERIFIED (`editing a service keeps its Kazakh text...`, `a hidden service warns...`) | `services_screen.dart`, `service_editor.dart` | P3 BE: скрытую услугу нельзя прочитать с переводами |
| Мастера и приглашения | VERIFIED (`team: invite code, availability and time off conflict`) | `team_tab.dart`, `specialist_screen.dart`, `invite_card.dart` | - |
| Календарь и список записей | VERIFIED (`calendar: the day, its views...`, `bookings: search, status chips...`) | `calendar/` | - |
| Создать и перенести запись | VERIFIED (`a walk-in visit is sent...`, `reschedule offers only free slots...`) | `walk_in_screen.dart` (только из календаря), `reschedule_screen.dart` | - |
| Подтвердить, назначить, начать, завершить, отменить, no-show | VERIFIED (`each status offers only its actions`, `decline asks first...`, `confirm sends the expected version...`) | `booking_actions.dart` | - |
| Расписание, перерывы, отпуска | VERIFIED (`a specialist keeps own breaks and hours...`) | `hours_screen.dart`, `specialist_schedule_screen.dart`, `time_off_screen.dart` | - |
| Клиентская база | BLOCKED | имя и маска телефона есть только внутри записи; `/partner/clients` нет | P2 BE |
| Финансы | VERIFIED (`finance shows the server totals...`, `a completed visit confirms the received amount...`) | `money/finance_screen.dart`, `booking_payment.dart` | - |
| Аналитика | IMPLEMENTED | `money/analytics_screen.dart` (расчёт по записям и finance report) | P3 BE: загрузка мастеров не показывается |
| Отзывы | PARTIAL | `reviews_screen.dart` - только чтение | P2 BE: нет ответа и жалобы/спора; отзывы без пагинации, при 200 средний балл скрывается |
| Споры по оплате | IMPLEMENTED (только reject с причиной) | `booking_payment.dart` | P2 BE: дальнейшего разбора спора нет |
| Уведомления и push | VERIFIED (`the bell counts unread events...`, `Beauty push registers with Beauty only...`) | `alerts/` | P1 BE: только Android (как у Client); P3 BE: салону нет напоминаний о визите |

## Pro (`apps/zangar_pro/lib/beauty/`)

| Поток | Статус | Доказательство | Пробел: приоритет, владелец |
|---|---|---|---|
| Домен и приглашение | VERIFIED (`a Beauty-only specialist gets...`, `with both domains...`, `a Home Services specialist can join a salon...`) | `workspaces.dart`, `invite.dart` | - |
| Сегодня | VERIFIED (`home: availability, figures...`) | `home_tab.dart` | - |
| Календарь и входящие | VERIFIED (`calendar: the day, then the week`, `bookings: status chips and search`) | `calendar_tab.dart`, `bookings_tab.dart` | - |
| Принять, отклонить, начать, завершить | VERIFIED (`accept, start and complete...`, `decline asks first...`, `a stale visit...`) | `appointment_screen.dart` | - |
| Расписание | VERIFIED (`the schedule shows own hours, breaks and time off`) - только чтение | `schedule_screen.dart` | P3 PRO: при выключенном направлении экран падает целиком, т.к. вместе с `/pro/schedule` ждёт закрытый `/public/salons/{id}` |
| Доступность | IMPLEMENTED | `availability_hero.dart` | - |
| Отпуск и изменение графика мастером | BLOCKED | записи time-off и schedule есть только в `/partner/*` | P2 BE |
| Портфолио | BLOCKED | нет `/pro` media API | P2 BE |
| Доход | VERIFIED (`income counts only paid visits...`) | `income_tab.dart` (история 62 дня) | P3 PRO |
| Отзывы | VERIFIED (`profile: rating of published reviews...`); DEV walker для Pro reviews не подтверждён (`NEXT_TASK.md`) | `reviews_screen.dart` | - |
| Лента и push | VERIFIED (`notifications: read all...`, `a Beauty push opens its visit...`) | `push.dart`, `shell.dart` | P1 BE: только Android |

## Control (`apps/zangar_control/lib/beauty/`)

| Поток | Статус | Доказательство | Пробел: приоритет, владелец |
|---|---|---|---|
| Направление и права | VERIFIED (`sections follow the Beauty permissions...`, `a console without a Beauty role...`) | `beauty_domain.dart` | - |
| Регистрация салона | IMPLEMENTED | `beauty_salon_form.dart` | P2 CONTROL+BE: владелец задаётся вручную Keycloak subject; самозаписи и редактирования салона нет |
| Модерация салонов, мастеров, услуг | PARTIAL; VERIFIED (`suspending a salon needs a reason...`) | `beauty_salon_screen.dart` (suspend/restore) | P2 BE: нет очереди проверки/одобрения |
| Категории | PARTIAL (только чтение) | `beauty_categories_screen.dart` | P1 BE: управляемого каталога нет (требование задачи) |
| Города | PARTIAL | список городов платформы для названий и формы; фильтр города только в аналитике (`beauty_analytics_screen.dart`) | P2 CONTROL: не передаётся `city` в partners, appointments, reviews, summary |
| Записи | VERIFIED (`the appointment registry filters by status...`) | `beauty_appointments_screen.dart` | - |
| Отзывы | VERIFIED (`a review is published through the API`) | `beauty_reviews_screen.dart` | - |
| Комиссии и выплаты | BLOCKED | API нет; `commission_tenge = 0` (V8). По `NEXT_TASK.md` решено: 0%, Direct Payment Mode | P3 BE/CONTROL |
| Аналитика | VERIFIED (`analytics reads the period and city...`) | `beauty_overview_screen.dart`, `beauty_analytics_screen.dart` | - |
| Жалобы | BLOCKED | эндпоинтов нет | P1 BE |
| Feature flags | VERIFIED (`flags_test.dart`: `a switch asks first...`) | `lib/flags/` (отдельный сервис флагов) | - |
| Аудит и операторы | VERIFIED (`operators cannot change themselves...`) | `beauty_operators_screen.dart`, `beauty_audit_list.dart` | P3 CONTROL: фильтры actor/action/даты не используются |

## Несовпадения контрактов и поведения

1. **P1 BUSINESS.** `PartnerFeatureFlagInterceptor` отдаёт 403 `feature_disabled` на все `/partner/**`, включая `GET /partner/me`. `HttpMembershipProbe` считает «не участник» только `not_a_partner` и `not_a_specialist`, поэтому получает `unknown`. В сборке с Beauty URL при выключенном флаге кабинета новый пользователь Home Services видит баннер «не удалось проверить» (`WorkspaceController.unchecked`). Pro этот код уже обрабатывает (`ProMeProbe`). Запуском не воспроизводилось.
2. **P2 BE/CLIENT.** 503 `direction_unavailable` не разобран отдельно ни в одном из приложений (общий текст ошибки), а Client остаётся «включён» (см. таблицу).
3. **P1 BE.** Регистрация push принимает только `android`; объём запуска включает iOS.
4. Ключи, которые читают `fromJson` пакета `zangar_beauty_api`, сверены скриптом с полями схем OpenAPI: расхождений не найдено. Типы и обязательность полей не проверялись.

## Эндпоинты Beauty, которые не вызывает ни одно приложение

- `GET /api/v1/catalog/services`.
- `GET /api/v1/{consumer,partner,pro}/realtime/events` - приложения подключены только к realtime Home Services. P2, CLIENT/BUSINESS/PRO: записи обновляются по push, опросу или вручную.
- Неиспользуемые параметры: `status/from/to` у consumer appointments; `status` у partner и pro appointments; `city` и `actor/action/from/to` в Control (кроме аналитики).

## Вызовы приложений без эндпоинта

Для Beauty не найдены. `/api/v1/control/feature-flags` принадлежит сервису флагов, а не Beauty.
