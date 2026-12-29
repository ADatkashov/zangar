# ZANGAR Control — implementation matrix

Текущая [матрица проверок по 117 позициям](CONTROL_AUDIT.csv) и [план](AUDIT_PLAN.md) уточняют исторические статусы ниже. Уровень API не означает визуальную или DEV-проверку.

> Аудит и план реализации административной панели Home Services MVP по референсам
> `design/home-services/control/`. Создано 2026-12-15 по итогам полного аудита пакета
> референсов, текущей реализации `apps/zangar_control` и backend API
> (`services/home-services/api/openapi.yaml`, API 1.55.0, Flyway до V35).
> Статусы: `NOT_STARTED` · `UI_IMPLEMENTED` · `BACKEND_INTEGRATED` · `E2E_VERIFIED` ·
> `VISUAL_VERIFIED` · `DONE` · `BLOCKED`. Статус без ссылки на доказательство
> (скриншот/CI/тест на текущем head) выше `BACKEND_INTEGRATED` не присваивается.

## 1. Факты аудита пакета референсов

Метод: просмотр контактных листов (`audit/contact*.jpg`, все экраны), автоматическая
классификация всех файлов пакета (OCR заголовков + детект активного пункта sidebar),
полноразмерный просмотр канонических и неопределённых файлов
(`ref-001, 003, 034(по манифесту), 040, 043, 055, 060`).

| Факт | Значение |
|---|---|
| Кандидатов в `candidates/` | 102 PNG |
| Размеры кандидатов | 73 × 1672×941, 25 × 1487×1058, 2 × 1671×941, 1 × 1670×941, 1 × 1536×1024 |
| Легаси-референсы в корне папки | `CTRL-001-create-partner.png`, `CTRL-002-access-denied.png` (2560×2048) — **сохранены**, их хэши отсутствуют в манифесте кандидатов |
| Манифест | `MANIFEST.tsv`: 102 строки, SHA-256 всех файлов сверены 102/102 |
| Точные byte-дубликаты | исключены составителем пакета |
| Семантические дубли/альтернативы | есть: несколько вариантов dashboard, профиля специалиста, истории заказов, деталей выплаты, списка администраторов и др. (см. колонку «Референс» — дубли указаны явно) |
| Ожидаемо по ТЗ владельца | 117 экранов |
| Уникальных типов экранов в пакете | 117 канонических слотов ниже; референс отсутствует для части слотов (помечены «нет») — пробелы зафиксированы, работа по остальным не блокируется |
| Противоречивые референсы | `ref-060` — food-delivery вариант (Курьеры, Рестораны и магазины, Доставки, Бургерная): **не канон**, адаптируется под Home Services (решение §6) |

Вывод аудита: количество PNG (102) ≠ количество экранов. После дедупликации по типам
экранов пакет покрывает большинство разделов, но не все 117 слотов (см. пометки «нет»),
а часть слотов покрыта несколькими альтернативными вариантами — каноническим считается
вариант с sidebar из `ref-001` (Главная, Клиенты, Бизнес, Специалисты, Заказы, Каталог,
Финансы, Споры и поддержка, Отзывы, Маркетинг, Аналитика, География, Администраторы,
Настройки) и едиными header (поиск, колокольчик, «Администратор»).

## 2. Каноническая дизайн-система (замерено с референсов)

- Sidebar: тёмно-фиолетовая, измерено `#402577` (градиент к `#412778` сверху, волна внизу);
  ширина ~17% канвы 1672 (при 1440×900 — ~240dp); логотип — фирменный знак ZANGAR в
  скруглённом квадрате + «ZANGAR Control» (не буква Z: варианты с Z-глифом на auth-экранах —
  отклонение, канон — знак из `ref-001`); активный пункт — фиолетовая «пилюля», иконка+подпись;
  внизу — «Свернуть меню» (варианты).
- Header: белый, поиск «Поиск по заказам, клиентам, специалистам…», колокольчик с точкой,
  аватар + «Администратор» (в части вариантов — селектор города и RU/тема на auth-экранах);
  под header — breadcrumbs вида «Заказы / Заказ №… / Смета».
- Рабочая область: фон ≈ `#FCFCFD`, белые карточки, радиус ~12–16, тонкая рамка
  `#F0F0F5`, заголовки Manrope/аналоги, основной акцент `#7939E4` (измерено на кнопке),
  статусы — цвет + текст (не только цвет).
- Тёмная тема и RU/KK/EN: в референсах представлены светлые варианты; тёмная тема и
  локализации реализуются из существующей темы `zangar_design` (как в остальных приложениях).

## 3. Роли и безопасность (факт на момент аудита)

- Доступ: Keycloak, роль `control` **и** audience `zangar-control-api` (backend — `@PreAuthorize`
  на каждом control-эндпоинте, guard-тест). Тонкая матрица ролей (суперадмин/поддержка/финансы)
  в realm и backend **отсутствует** — один `control` доступ ко всем разделам. Разделение ролей:
  `BLOCKED` (нужно решение по модели ролей, слот 105).
- SMS-OTP вход для Control из референсов (`ref-043`) **не реализуется**: production Control —
  пароль + TOTP в системном браузере Keycloak (ADR/identity-модель), в приложении допустим
  только существующий путь `zangar_identity`. Отклонение зафиксировано в §6.
- Маскирование ПДн, аудит критических операций — требования к новым экранам/эндпоинтам этапов.

## 4. Маршруты

Логические маршруты слотов (реализация — Flutter-навигация; web deep links — этап авторизации
и роутинга). Префикс `/control`.

## 5. Матрица экранов (117)

Статус «сейчас» — по инвентаризации кода `apps/zangar_control` (28 lib-файлов) и OpenAPI на
2026-12-15. Ни один экран не имеет `VISUAL_VERIFIED`/`DONE` относительно этого пакета
референсов: скриншоты по новому пакету ещё не получены.

| № | Экран | Раздел | Референс (кандидат(ы)) | Маршрут | API | Статус | Файлы / evidence |
|---|---|---|---|---|---|---|---|
| 001 | Вход | Auth | ref-034 (+варианты auth) | `/control/sign-in` | Keycloak OIDC (`zangar-control`) | BACKEND_INTEGRATED | `ui/sign_in_screen.dart`, `auth/control_auth.dart`; отклонение §6.1 |
| 002 | Подтверждение входа (код) | Auth | ref-043 | `/control/sign-in/confirm` | Keycloak (хостится вне приложения) | BACKEND_INTEGRATED | Keycloak flow; кастомный SMS-экран не реализуется §6.1 |
| 003 | MFA enrollment (QR) | Auth | ref-040 | `/control/sign-in/mfa-setup` | Keycloak TOTP enrollment | BACKEND_INTEGRATED | Keycloak flow |
| 004 | Восстановление доступа | Auth | ref-003 | `/control/recover` | Keycloak recovery | BACKEND_INTEGRATED | Keycloak flow; форма email/phone из референса — отклонение §6.1 |
| 005 | Доступ запрещён | Auth | CTRL-002, ref-055 | `/control/forbidden` | — (403 `{code,message,correlationId,timestamp}`) | UI_IMPLEMENTED | `ui/access_denied_screen.dart` (выделенный экран: замок, заголовок/текст из `forbiddenTitle/Body`, кнопки «На главную»/«Настройки»); подключён в forbidden-состояние `ui/queue_screen.dart`, выходы — через shell; скриншот сверен с ref-055 (opt-in харнесс) |
| 006 | Dashboard | Главная | ref-060, ref-068 относится к событиям | `/control/` | `GET /control/dashboard (1.82.0)`, списки orders/partners/disputes/support | BACKEND_INTEGRATED | Периоды привязаны к дате Алматы. Серия за сутки по часам, за неделю и месяц по дням. Графики и статусы по выбранному периоду. Сервер группирует все заказы за 60 дней и считает клиентов, компании и просроченные заказы по всей базе. Резервный расчёт по 200 заказам показывает предупреждение на границе выборки. Карта и топ городов отсутствуют. Снимки 006 и ctrl-overview в docs/control/captures с тестовыми зависимостями. DEV не проверен. |
| 007 | Центр событий | Главная | ref-148 | `/control/events` | нет (есть `/control/booking-requests/{id}/events` по заказу) | NOT_STARTED | — |
| 008 | Требуют внимания | Главная | ref-068 | `/control/` (блок dashboard) | частично (disputes/support списки) | UI_IMPLEMENTED | `shell/overview_screen.dart` |
| 009 | Клиенты: список | Клиенты | ref-130 | `/control/clients` | `GET /control/clients/page` (API 1.81.0), `GET /control/clients` | BACKEND_INTEGRATED | Поиск по имени и ID, сортировка, активность по заказам, страницы по 10. Единый снимок PostgreSQL для итогов и строк. При 404 старый список до 500 записей с предупреждением. Фильтры по городу, регистрация, телефон, блокировки Keycloak и экспорт недоступны. Два сравнения виджета в docs/control/captures. DEV не проверен. |
| 010 | Клиенты: карточка (обзор) | Клиенты | нет | `/control/clients/{id}` | нет | BLOCKED | нужен backend: карточка клиента (профиль в Keycloak, не в сервисе) |
| 011 | Клиенты: история заказов | Клиенты | нет | `/control/clients/{id}/orders` | нет привязки клиент→заказы в control API | BLOCKED | — |
| 012 | Клиенты: адреса | Клиенты | нет | `/control/clients/{id}/addresses` | нет в control | BLOCKED | адреса живут в `/me/*` (consumer scope) |
| 013 | Клиенты: отзывы и жалобы | Клиенты | нет | `/control/clients/{id}/reviews` | нет | BLOCKED | — |
| 014 | Клиенты: блокировка/разблокировка | Клиенты | нет (действие на карточке) | `/control/clients/{id}` (modal) | нет | BLOCKED | блокировка = Keycloak admin plane, решения нет |
| 015 | Бизнес: список компаний | Бизнес | отдельного референса в пакете нет (композиция по общим паттернам Control) | `/control/business` | `GET /control/partners` (+tradeName/city/phone/createdAt/счётчики, API 1.62.0) | BACKEND_INTEGRATED | `ui/business_screen.dart`: KPI, поиск, десктоп-таблица/мобильные карточки, диалог фактов со специалистами; доказательства: `design/verification/control/ref015_before.png`, `ref015_after.png` (2 круга, «до» — форма онбординга без списка) |
| 016 | Бизнес: заявки на подключение | Бизнес | — (applications) | `/control/business/applications` | `/control/business-applications*` | BACKEND_INTEGRATED | `applications/applications_screen.dart` (вкладка «Заявки» в разделе Бизнес) |
| 017 | Бизнес: заявка — документы и решение | Бизнес | — (applications detail) | `/control/business/applications/{id}` | `.../decision`, `.../history`, `.../logo` | BACKEND_INTEGRATED | `applications/applications_screen.dart` |
| 018 | Бизнес: карточка компании | Бизнес | ref-039 (сотрудники — часть карточки) | `/control/business/{id}` | `GET /control/partners` (детали ограничены) | PARTIALLY_IMPLEMENTED | Сведения о компании, переходы к заказам, начислениям и рейтингу. Нет приостановки деятельности. ref-039 показывает сотрудников. В карточке компании есть диалог без вкладок. |
| 019 | Бизнес: услуги компании | Бизнес | нет отдельного | `/control/business/{id}/services` | `GET /control/services` (все партнёры) | UI_IMPLEMENTED | `ui/directory_screen.dart` (`_ServicesView`, общий каталог) |
| 020 | Бизнес: сотрудники | Бизнес | ref-039, ref-061 | `/control/business/{id}/employees` | `GET /control/partners/{id}/specialists` (частично) | UI_IMPLEMENTED | `ui/onboarding_screen.dart`, `ui/specialist_accounts_screen.dart` |
| 021 | Бизнес: специалисты компании | Бизнес | — | `/control/business/{id}/specialists` | `GET /control/partners/{id}/specialists` | UI_IMPLEMENTED | `ui/specialist_accounts_screen.dart` |
| 022 | Бизнес: заказы компании | Бизнес | нет | `/control/business/{id}/orders` | GET /api/v1/control/order-history?partnerId=… | PARTIALLY_IMPLEMENTED | Поиск и страницы по 8 заказов на сервере, фильтр завершённых, переход к деталям. Нет фильтра периода. |
| 023 | Бизнес: финансы компании | Бизнес | нет | `/control/business/{id}/finance` | GET /api/v1/control/payments/payouts?partnerId=… и /payouts/{partnerId}/legs | PARTIALLY_IMPLEMENTED | Начисления, удержания и итог по ID партнёра. Последние 200 операций. Расчёты моделируются, переводы не выполняются. |
| 024 | Бизнес: рейтинг компании | Бизнес | нет | `/control/business/{id}/rating` | `GET /api/v1/control/performance?partnerId={id}` | BACKEND_INTEGRATED | `ui/performance_screen.dart`, Отдельного эталона нет. Общий компонент с 031. Нет отдельного сравнения по филиалам. DEV не проверен. |
| 025 | Бизнес: создание партнёра | Бизнес | CTRL-001 | `/control/business/new` | `POST /control/partners` (через onboarding) | BACKEND_INTEGRATED | `ui/onboarding_screen.dart`, тест `onboarding_test.dart` |
| 026 | Специалисты: список | Специалисты | ref-121 (табличный паттерн) | `/control/specialists` | `GET /control/specialists` (добавлен, API 1.64.0, 232 ops) | BACKEND_INTEGRATED | `ui/specialists_screen.dart`: KPI (всего/привязаны/без проверки), поиск по имени/компании/телефону, фильтр привязки чипами, десктоп-таблица (специалист+телефон/компания/специализация/привязка/проверка+ограничение/дата) и мобильные карточки; доказательства: `design/verification/control/ref026_before.png`, `ref026_after.png` (2 круга). Subject Keycloak не экспонируется (только флаг linked) |
| 027 | Специалисты: заявки на подключение | Специалисты | ref-121 | `/control/specialists/applications` | нет | BLOCKED | нет backend-очереди заявок специалистов: специалистов создаёт партнёр, сущности заявки нет — очередь не имитируется |
| 028 | Специалисты: профиль | Специалисты | ref-025, ref-142 (дубль-варианты) | `/control/specialists/{id}` | `GET /control/specialists` + per-partner список | UI_IMPLEMENTED | диалог специалиста в `specialists_screen.dart` (факты: компания/специализация/телефон/дата) и прежний per-partner экран аккаунтов |
| 029 | Специалисты: проверка документов | Специалисты | ref-053, ref-083 (вариант) | `/control/specialists/{id}/verification` | `PUT /control/specialists/{id}/verification` | BACKEND_INTEGRATED | переключатель «Документы проверены» в диалоге специалиста (+ прежний экран аккаунтов). Ограничение: backend хранит только флаг verified — списка документов, чек-листа и комментария проверяющего из ref-053 нет в контракте, не имитируются |
| 030 | Специалисты: история заказов | Специалисты | ref-070, ref-168 | `/control/specialists/{id}/orders` (путь в интерфейсе через профиль) | GET /api/v1/control/order-history?specialistId=… | PARTIALLY_IMPLEMENTED | Поиск и страницы по 8 заказов на сервере, фильтр завершённых, переход к деталям. При 404 старого сервера доступны только первые 200. Нет сумм оплаты, клиента и рейтинга. |
| 031 | Специалисты: рейтинг и показатели | Специалисты | ref-179 | `/control/specialists/{id}/rating` | `GET /api/v1/control/performance?specialistId={id}` | BACKEND_INTEGRATED | `ui/performance_screen.dart`, Нет фото и кнопки редактирования. Другая шапка и график без заливки. Нет дельт и четвёртой вкладки. Нет SLA и оснований для отнесения отмены к специалисту. DEV не проверен. |
| 032 | Специалисты: услуги специалиста | Специалисты | ref-172 | `/control/specialists/{id}/services` | нет | NOT_STARTED | — |
| 033 | Специалисты: привязка аккаунта Pro | Специалисты | ref-112 | `/control/specialists/{id}/link` | `PUT /control/partners/{id}/specialists/{sid}/account` | BACKEND_INTEGRATED | поле subject + кнопка привязки в диалоге специалиста (`specialists_screen.dart`) и прежний экран аккаунтов; DEV-пруф #163 |
| 034 | Специалисты: блокировка и деактивация | Специалисты | ref-078 | `/control/specialists/{id}` (danger zone) | `PUT /control/specialists/{id}/restriction` | BACKEND_INTEGRATED | переключатель ограничения в диалоге специалиста; прежний экран аккаунтов — с подтверждающим диалогом (ADR-011: поддержка остаётся доступной) |
| 035 | Специалисты: контроль доступности | Специалисты | нет отдельного | `/control/specialists/{id}/availability` | `GET /control/specialists/{id}/schedule` (добавлен, API 1.76.0, 242 ops) + `available` в списке | BACKEND_INTEGRATED | диалог специалиста: факт «На смене» (своя доступность Pro, read-only) и секция «Рабочее расписание» из specialist_schedule (пусто = действуют часы компании); управление доступностью остаётся Pro self-service, Control только видит |
| 036 | Заказы: мониторинг | Заказы | ref-062, ref-164 (вариант) | `/control/orders/monitoring` | `GET /control/booking-requests` | BACKEND_INTEGRATED | `ui/orders_screen.dart` (сводка по статусам поверх загруженного списка, `orders-summary`; realtime-обновления нет — честный снапшот списка) |
| 037 | Заказы: все заказы | Заказы | ref-164 (список) | `/control/orders` | `GET /control/booking-requests` (+поля orderNumber/price/slotMinutes, API 1.57.0) | BACKEND_INTEGRATED | `ui/orders_screen.dart`: мониторинг по ref-164 — KPI-ряд, сегменты со счётчиками, поиск, десктоп-таблица (№/Услуга/Компания/Адрес/Специалист/Статус/Время/Сумма); доказательства: `design/verification/control/ref037_before.png`, `ref037_after.png` (2 круга сверки); ограничения: колонка «Клиент» невозможна (backend не отдаёт consumer identity в control-списке), город/пагинация — нет серверной пагинации (честно «Показано: N») |
| 038 | Заказы: проблемные и просроченные | Заказы | ref-004, ref-100 (вариант) | `/control/orders/problems` | нет признака «проблемный» в API — фильтр клиентский по загруженному списку | BACKEND_INTEGRATED | `ui/orders_screen.dart` (чипса «Требуют внимания»: незавершённые с прошедшим слотом, правило `problemOrders` из dashboard; серверный признак — будущий backend) |
| 039 | Заказы: карточка (обзор) | Заказы | ref-016, ref-101 (tabs-вариант) | `/control/orders/{id}` | `GET /control/booking-requests/{id}/events, photos, estimates` | BACKEND_INTEGRATED | `ui/orders_screen.dart` (`OrderDetailScreen`): вкладки ref-101, сводная плашка, степпер статусов из событий, факты заказа; доказательства: `design/verification/control/ref039_before.png`, `ref039_after.png` (2 круга); ограничения: карточка Клиента и действия (переназначение/отмена/PDF) не имитируются — нет данных/прав в контракте (045/046 BLOCKED) |
| 040 | Заказы: история изменений | Заказы | ref-101 (tab «Статусы») | `/control/orders/{id}/events` | `GET .../{id}/events` | BACKEND_INTEGRATED | `OrderDetailScreen` (вкладка «Статусы»: степпер + список событий) |
| 041 | Заказы: смета и дополнительные работы | Заказы | ref-001, ref-101 (tab) | `/control/orders/{id}/estimate` | `GET /control/booking-requests/{id}/estimates` (добавлен, API 1.58.0, 226 ops) | BACKEND_INTEGRATED | `ui/orders_screen.dart` (вкладка сметы: работы/доп. работы с чекбоксами, итог, статус сметы); доказательства: `design/verification/control/ref041_after.png`; ограничения: блок клиента (имя/телефон) и PDF-документы не имитируются — нет control-контракта |
| 042 | Заказы: исполнитель | Заказы | ref-101 (tab) | `/control/orders/{id}/specialist` | данные в составе заказа | UI_IMPLEMENTED | `OrderDetailScreen` (вкладка «Исполнитель»: имя/компания/статус; рейтинг и фото недоступны в контракте) |
| 043 | Заказы: фотоотчёт | Заказы | ref-109, ref-123 (дубли) | `/control/orders/{id}/photos` | `GET .../{id}/photos`, `.../photos/{photoId}/view` | BACKEND_INTEGRATED | `OrderDetailScreen` (вкладка «Фотоотчёт», before/after/evidence) |
| 044 | Заказы: коммуникации | Заказы | ref-101 (tab) | `/control/orders/{id}/messages` | нет единого треда заказа для Control | BLOCKED | вкладка показывает честное blocked-состояние; dispute/support треды — отдельные (067+, 072+) |
| 045 | Заказы: перенос даты и времени | Заказы | ref-046 | `/control/orders/{id}/reschedule` | нет control-action (перенос — Business) | BLOCKED | state machine: перенос только Business/Consumer |
| 046 | Заказы: отмена заказа | Заказы | ref-147 | `/control/orders/{id}/cancel` | нет control-action | BLOCKED | отмена — Business/Consumer по контракту |
| 047 | Заказы: карта активных заказов | Заказы | ref-063 | `/control/orders/map` | `GET /control/booking-requests` (координаты в составе заказа) | BACKEND_INTEGRATED | переключатель «Список/Карта» в разделе Заказы: карта KUNDE с маркерами заказов текущей выборки (сегмент+поиск), центр — средняя точка, список ниже открывает карточку заказа; доказательства: `design/verification/control/ref047_after.png` («до» — списка без карты: `ref037_after.png`). Ограничения: маршруты/ETA/колонка клиента из ref-063 не имитируются (нет данных); тайлы в widget-test harness не рендерятся (спиннер) — на устройстве та же карта работает в деталях заказа |
| 048 | Заказы: оплата по заказу | Заказы | ref-101 (tab «Оплата»-часть) | `/control/orders/{id}/payment` | `GET /control/payments/{intentId}/settlement` + `paymentIntentId` в control-заказе (API 1.66.0) | BACKEND_INTEGRATED | вкладка «Оплата» в карточке заказа: статус/провайдер, серверные суммы (платёж/комиссия/возврат/выплата партнёру/комиссия нетто) и движения по оплате; без интента — честное пустое состояние; доказательства: `design/verification/control/ref048_after.png` (2 круга). Суммы никогда не считаются на клиенте Прямая оплата: способ, комиссия 0%, кто и когда подтвердил, открытые возвраты, история; без settlement (`direct-order-tab-light.png`). |
| 049 | Каталог: категории | Каталог | ref-106 (вкладка) | `/control/catalog/categories` | `GET/POST/PUT /control/categories` | BACKEND_INTEGRATED | `ui/catalog_screen.dart` (вкладка «Категории»), `catalog/catalog_api.dart` |
| 050 | Каталог: подкатегории | Каталог | ref-011 | `/control/catalog/categories/{id}/subcategories` | подкатегории — те же categories (плоский список)* | UI_IMPLEMENTED | плоский список категорий; иерархии в контракте нет |
| 051 | Каталог: создание категории | Каталог | — (форма ref-194) | `/control/catalog/categories/new` | `POST /control/categories` | UI_IMPLEMENTED | шит создания/редактирования в `catalog_screen.dart` (RU/KK/EN + активность) |
| 052 | Каталог: редактирование категории | Каталог | ref-194 | `/control/catalog/categories/{id}/edit` | `PUT /control/categories/{id}` + image endpoints | UI_IMPLEMENTED | тот же шит по тапу на категорию |
| 053 | Каталог: услуги | Каталог | ref-106 | `/control/catalog/services` | `GET /control/services` (+featured/createdAt, API 1.63.0) | BACKEND_INTEGRATED | `ui/catalog_screen.dart`: заголовок/вкладки по ref-106, поиск, фильтры статуса/категории чипами (dropdown material_ui переполняется в узкой ширине — зафиксированное отклонение), десктоп-таблица (Услуга/Категория-пилюля/Цена «от» с разделителем/Статус/Создана/featured-звезда/публикация-switch), мобильные карточки; доказательства: `design/verification/control/ref053_before.png`, `ref053_after.png` (2 круга). Ограничения: дата — создания, не обновления (updated_at у service_offer нет); «+Добавить услугу»/Импорт-Экспорт/Подкатегории/Пакеты — нет backend-контракта, не имитируются (054–057, 060 BLOCKED) |
| 054 | Каталог: создание услуги | Каталог | ref-117 | `/control/catalog/services/new` | создания услуги Control нет (услугу создаёт партнёр) | BLOCKED | противоречие референса контракту: создание — Business; Control только модерация |
| 055 | Каталог: редактирование услуги | Каталог | ref-175, ref-187 (вариант) | `/control/catalog/services/{id}/edit` | `activate/deactivate/featured` есть; полного PUT нет | BLOCKED | по референсу форма полная — нужен контракт |
| 056 | Каталог: карточка услуги | Каталог | нет | `/control/catalog/services/{id}` | есть в составе списка | UI_IMPLEMENTED | диалог «Об услуге» по тапу на строку/карточку услуги: партнёр, город, категория, цена, статус, featured, дата создания (все поля — из control-списка) |
| 057 | Каталог: управление изображениями | Каталог | ref-095 | `/control/catalog/services/{id}/images` | gallery — partner/manage; control image есть у категорий/баннеров | BLOCKED | нужен control-контракт изображений услуг |
| 058 | Каталог: популярные и рекомендуемые | Каталог | ref-045, ref-106 | `/control/catalog/featured` | `PUT /control/services/{id}/featured` (+поле featured в control-списке, API 1.63.0) | BACKEND_INTEGRATED | звезда featured в таблице/карточках услуг (`catalog_screen.dart`); сортировка control-списка — featured первыми |
| 059 | Каталог: доступность по городам | Каталог | ref-027, ref-102 (дубли) | `/control/catalog/cities` | `GET /cities?lang=` + `GET /control/services` (существующие) | BACKEND_INTEGRATED | вкладка «Города» в каталоге: активные города словаря со счётчиками активных услуг и партнёров из загруженного control-списка (серверный кап 500 — счётчики являются нижней границей, что следует из паттерна «Показано: N»); доказательства: `design/verification/control/ref059_after.png` (2 круга) |
| 060 | Каталог: атрибуты услуги | Каталог | ref-117/ref-175 (поля формы) | `/control/catalog/services/{id}/attributes` | нет | BLOCKED | контракт атрибутов отсутствует |
| 061 | Финансы: платежи и транзакции | Финансы | ref-096 | `/control/finance/payments` | `GET /control/payments` (добавлен, API 1.67.0, 233 ops) | BACKEND_INTEGRATED | `ui/finance_screen.dart`: KPI (всего/сумма/возвращено по загруженному списку), поиск, сегменты Все/Возвраты/Ошибки, десктоп-таблица и мобильные карточки; доказательства: `design/verification/control/ref061_before.png` (blocked-экран), `ref061_after.png` (2 круга). Consumer identity не экспонируется; «выплаты бизнесу» из ref-096 — нет payout-сущности (064) Прямая оплата: фильтры режим/способ, KPI «Ждут подтверждения» вместо комиссии, колонка «Способ», вкладки «Ручные возвраты», «Сверка», «Режим оплаты» (`direct-payments-before.png` -> `direct-payments-light.png`, `direct-payments-phone.png`, `direct-reconciliation-dark.png`). |
| 062 | Финансы: детали платежа | Финансы | ref-031 | `/control/finance/payments/{id}` | `GET /control/payments/{intentId}/settlement` (существующий) | PARTIALLY_IMPLEMENTED | Показаны ID платежа, статус, сумма, комиссия, возврат и моделируемый расчёт. Нет PDF. Диалог вместо отдельного экрана. Нет таймлайна и блока участников. Прямая оплата: отдельный экран с подтверждением бизнеса/мастера (не банковская проверка), историей по ролям и ручными возвратами (`direct-card-before.png` -> `direct-card-light.png`, `direct-card-phone.png`). |
| 063 | Финансы: возвраты | Финансы | ref-029 (часть настроек) | `/control/finance/refunds` | список по `refundedTenge>0`/статусам; действие `POST .../refund` существует | PARTIALLY_IMPLEMENTED | сегмент «Возвраты» в списке платежей (фильтр по возвращённым суммам/статусам на загруженном списке); кнопка оформления возврата не добавлена — действие требует отдельного этапа подтверждения/аудита ref-029 показывает настройки платежей. Для возвратов отдельный эталон не подтверждён. Прямая оплата: запрос возврата у бизнеса, список и закрытие/отзыв с причиной (`direct-returns-light.png`). |
| 064 | Финансы: выплаты партнёрам | Финансы | ref-018 | `/control/finance/payouts` | `GET /control/payments/payouts` (добавлен, API 1.68.0, 235 ops) | BACKEND_INTEGRATED | вкладка «Выплаты партнёрам»: начисленные суммы из settlement-ledger по партнёрам (payable − clawbacks, число операций). Честно: это симулированные начисления, НЕ переводы — payout-сущности/реквизитов/статусов выплат в MVP нет, операции из ref-018 не имитируются; доказательства: `design/verification/control/ref064_after.png` (2 круга, круг 2 — фикс overflow 320dp/200% единым скроллом) В режиме прямой оплаты вкладка выплат скрыта: долгов платформы и партнёров нет. |
| 065 | Финансы: детали выплаты | Финансы | ref-033, ref-143 (дубли) | `/control/finance/payouts/{id}` | GET /api/v1/control/payments/payouts?partnerId=… и /payouts/{partnerId}/legs | PARTIALLY_IMPLEMENTED | Начисления, удержания и итог по ID партнёра. Последние 200 операций. Расчёты моделируются, переводы не выполняются. |
| 066 | Финансы: отчёты и экспорт | Финансы | ref-082 | `/control/finance/reports` | `GET /control/payments` (существующий) | PARTIALLY_IMPLEMENTED | CSV по фильтрам среди последних 500 платежей. Web скачивает файл, приложение копирует по явному нажатию. Нет отчёта за произвольный период и PDF. Вместо отчёта с графиками доступна выгрузка выбранных строк. |
| 067 | Споры: список | Споры и поддержка | ref-181 | `/control/disputes` | `GET /control/disputes` (все статусы + контекст заказа, API 1.59.0) | BACKEND_INTEGRATED | `ui/queue_screen.dart`: KPI-ряд, сегменты со счётчиками, поиск, фильтр типа спора, десктоп-таблица; доказательства: `design/verification/control/ref067_before.png`, `ref067_after.png` (2 круга); ограничения: № спора — короткий UUID (человеческого номера в контракте нет), клиент не показывается (приватность), «Просрочено»/SLA — нет поля срока, пагинация — честно «Показано: N» |
| 068 | Споры: карточка спора | Споры и поддержка | ref-019 | `/control/disputes/{id}` | `GET /control/disputes`, messages | BACKEND_INTEGRATED | `ui/dispute_screen.dart`: суть спора, заказ, исполнитель, позиции сторон (тред), доказательства, действия+решение, ход рассмотрения; доказательства: `design/verification/control/ref068_after.png` (скриншота «до» нет — capture детали добавлен вместе с редизайном); ограничения: клиент без имени/телефона (приватность), финансовые данные/удержание не имитируются (нет payment-read), «Назначить ответственным» — нет assignee в контракте |
| 069 | Споры: рассмотрение доказательств | Споры и поддержка | ref-161 | `/control/disputes/{id}/evidence` | `GET .../messages`, `.../photos/{photoId}/view` | UI_IMPLEMENTED | `ui/dispute_screen.dart` (секция «Доказательства» из фото треда) |
| 070 | Споры: принятие решения | Споры и поддержка | ref-176 | `/control/disputes/{id}/resolve` | `POST /control/disputes/{id}/resolve` | BACKEND_INTEGRATED | `ui/dispute_screen.dart` (карточка «Действия»: исход + пояснение, single-flight) Прямая оплата: решение с суммой, которую бизнес должен вернуть клиенту (`direct-dispute-light.png`). |
| 071 | Споры: история разрешённых | Споры и поддержка | ref-127 | `/control/disputes?status=resolved` | `GET /control/disputes` (сегменты по статусам) | BACKEND_INTEGRATED | `ui/queue_screen.dart` (сегменты Решено/Отклонено/Отозван поверх списка всех статусов) |
| 072 | Поддержка: обращения (список) | Споры и поддержка | ref-177 | `/control/support` | `GET /control/support-requests` (все статусы + контекст заказа, API 1.60.0) | BACKEND_INTEGRATED | `ui/support_queue_screen.dart`: заголовок по ref-177, сегменты со счётчиками, поиск, фильтр категории, десктоп-таблица; доказательства: `design/verification/control/ref072_after.png` (2 круга, «до» не снимался — capture добавлен с редизайном); ограничения: клиент/приоритет/ответственный не показываются (нет в контракте), просрочка — нет поля срока |
| 073 | Поддержка: карточка обращения | Споры и поддержка | ref-030 | `/control/support/{id}` | `GET/POST .../messages`, `.../reply`, photos | BACKEND_INTEGRATED | `ui/support_queue_screen.dart` (`SupportReplyScreen`): факты обращения, тред пузырями с композером ответа, доказательства из фото треда, карточка заказа; доказательства: `design/verification/control/ref073_after.png`; ограничения: быстрые действия смены статуса/назначения и внутренние примечания не имитируются (нет backend) |
| 074 | Поддержка: SLA и показатели | Споры и поддержка | ref-190 | `/control/support/sla` | нет SLA-полей в контракте | NOT_STARTED | нужен backend или честный «не подключено» |
| 075 | Поддержка: назначение ответственного | Споры и поддержка | ref-030 (действие) | `/control/support/{id}/assign` | нет assignee в контракте | BLOCKED | — |
| 076 | Отзывы: все отзывы | Отзывы | ref-090 | `/control/reviews` | `GET /api/v1/control/reviews + /summary` | PARTIALLY_IMPLEMENTED | Таблица на широком экране, фильтры публикации и оценки, поиск, серверная пагинация по 10, общая статистика из PostgreSQL. Нет фильтра периода и экспорта. |
| 077 | Отзывы: модерация | Отзывы | ref-120 | `/control/reviews/moderation` | `PUT /api/v1/control/reviews/{id}/publication` | PARTIALLY_IMPLEMENTED | Публикация и снятие с публикации записываются в одной транзакции с журналом. Нет отдельных стадий жалоб, отклонения и массовых операций. |
| 078 | Отзывы: карточка отзыва | Отзывы | ref-125 | `/control/reviews/{id}` | `GET /api/v1/control/reviews/{id} + /photos/{photoId}/view` | PARTIALLY_IMPLEMENTED | Полноэкранная карточка, переходы в пределах страницы, до 20 записей истории с V37. Фото доступны по нажатию. Нет ответов и редактирования текста. |
| 079 | Отзывы: жалобы на отзывы | Отзывы | ref-157 | `/control/reviews/complaints` | нет | BLOCKED | — |
| 080 | Отзывы: аналитика рейтингов | Отзывы | ref-124 | `/control/reviews/analytics` | нет | NOT_STARTED | — |
| 081 | Маркетинг: панель | Маркетинг | ref-180 | `/control/marketing` | нет | BLOCKED | нет backend маркетинга |
| 082 | Маркетинг: кампании | Маркетинг | ref-137 | `/control/marketing/campaigns` | нет | BLOCKED | — |
| 083 | Маркетинг: баннеры | Маркетинг | ref-166 | `/control/marketing/banners` | `GET /control/banners` (добавлен, API 1.71.0, 239 ops) + существующий image upload | BACKEND_INTEGRATED | `ui/marketing_screen.dart`: KPI, поиск, таблица/карточки (название+подзаголовок, действие, города, порядок, статус, наличие изображения); доказательства: `design/verification/control/ref166_before.png` (blocked), `ref166_after.png` (2 круга). Периоды/сегменты/банки из ref-166 не имитируются (нет в модели) |
| 084 | Маркетинг: создание баннера | Маркетинг | ref-074 | `/control/marketing/banners/new` | `POST/PUT /control/banners` + двухшаговый image upload (существующий) | BACKEND_INTEGRATED | шит создания/редактирования: тексты RU/KK/EN, тип действия + целевой UUID, порядок, города, активность; для существующего баннера — кнопка загрузки изображения (image_picker → presigned PUT → confirm, валидация типа/размера на клиенте зеркалит сервер) |
| 085 | Маркетинг: промокоды | Маркетинг | ref-193 | `/control/marketing/promo-codes` | нет | BLOCKED | промокодов нет в домене MVP |
| 086 | Маркетинг: создание промокода | Маркетинг | ref-010 | `/control/marketing/promo-codes/new` | нет | BLOCKED | — |
| 087 | Маркетинг: уведомления и рассылки | Маркетинг | ref-171 | `/control/marketing/notifications` | уведомления — derived from events, рассылок нет | BLOCKED | push/email не подключены (§7) |
| 088 | Аналитика: общая | Аналитика | ref-128 | `/control/analytics` | агрегаты по существующим спискам; `city`/`categoryId` в заказе (API 1.70.0) | BACKEND_INTEGRATED | `ui/analytics_screen.dart`: KPI выборки, динамика по дням (14 дней), донат по статусам, бары по городам/категориям, топ компаний; доказательства: `design/verification/control/ref128_before.png` (blocked), `ref128_after.png` (2 круга, круг 2 — фикс overflow 320dp/200%). Честно: агрегаты по newest-first выборкам (заказы ≤200, платежи ≤500) — нижняя граница, плашка на экране; диапазоны периодов, дельты к прошлому периоду, пользователи и карта страны из ref-128 не имитируются (нет источника) |
| 089 | Аналитика: заказы | Аналитика | ref-163 | `/control/analytics/orders` | те же списки | BACKEND_INTEGRATED | те же блоки на одном экране аналитики (динамика/статусы/города/категории/топ компаний); GMV — только по снимкам цен выполненных заказов выборки; отдельной страницы/экспорта нет (096 BLOCKED) |
| 090 | Аналитика: клиенты | Аналитика | ref-134, ref-067 (конверсия — 095) | `/control/analytics/clients` | `GET /control/clients` (существующий) | BACKEND_INTEGRATED | вкладка «Клиенты»: KPI выборки клиентов, доля повторных заказов, топ клиентов по числу заказов; доказательства: `design/verification/control/ref090_after.png`. Когортного удержания нет (095) |
| 091 | Аналитика: бизнес | Аналитика | ref-085, ref-156 (вариант) | `/control/analytics/business` | `GET /control/partners` + заказы (существующие) | BACKEND_INTEGRATED | вкладка «Бизнес»: компании/с услугами/новые за 7 дней, бары по городам, топ компаний по заказам выборки |
| 092 | Аналитика: специалисты | Аналитика | ref-006 | `/control/analytics/specialists` | `GET /control/specialists` (существующий) | BACKEND_INTEGRATED | вкладка «Специалисты»: всего/привязаны/проверены, бары по компаниям |
| 093 | Аналитика: услуги и категории | Аналитика | ref-178 | `/control/analytics/services` | `GET /control/services` + категории (существующие) | BACKEND_INTEGRATED | вкладка «Услуги»: активные/рекомендуемые/категории, бары активных услуг по категориям и городам |
| 094 | Аналитика: финансы | Аналитика | — (ref-082 отнесён к 066) | `/control/analytics/finance` | платежи + выплаты (существующие) | BACKEND_INTEGRATED | вкладка «Финансы»: успешно оплачено, комиссия успешных, возвращено, начислено партнёрам нетто, платежи по статусам |
| 095 | Аналитика: конверсия и удержание | Аналитика | ref-067 | `/control/analytics/retention` | нет | BLOCKED | — |
| 096 | Аналитика: отчёты и экспорт | Аналитика | ref-144 | `/control/analytics/reports` | нет экспорта | BLOCKED | — |
| 097 | География: города | География | — (ref-182 — настройки города) | `/control/geography/cities` | `GET /control/cities` (добавлен, API 1.72.0, 240 ops) | BACKEND_INTEGRATED | экран «География»: KPI (всего/активных/с гео-рамкой), поиск, список городов со статусом и диапазоном широт, диалог фактов (имена RU/KK/EN, центр, рамка); доказательства: `design/verification/control/ref097_before.png` (blocked), `ref097_after.png` (2 круга). Только чтение: редактирование настроек города (098) и зоны (099) не имитируются |
| 098 | География: настройки города | География | ref-182 | `/control/geography/cities/{code}` | `PUT /control/cities/{slug}` (добавлен, API 1.73.0, 241 ops) | BACKEND_INTEGRATED | шит редактирования города: имена RU/KK/EN, активность, центр и рамка с валидацией (полная рамка или нет, south<north/west<east, центр внутри рамки — 422 invalid_geo_box на сервере и на клиенте); создание/удаление городов не реализовано (slug — путь, новые города — миграциями) |
| 099 | География: карта покрытия и зоны | География | ref-007 | `/control/geography/zones` | нет зон в контракте | BLOCKED | зоны обслуживания не моделируются |
| 100 | География: редактирование зоны | География | ref-149 | `/control/geography/zones/{id}/edit` | нет | BLOCKED | — |
| 101 | География: районы и доступность | География | ref-091 | `/control/geography/districts` | нет | BLOCKED | — |
| 102 | Администраторы: список | Администраторы | ref-129, ref-188 (дубли) | `/control/admins` | нет (Keycloak admin plane закрыт edge-secret) | BLOCKED | нужно отдельное решение по identity admin API |
| 103 | Администраторы: создание | Администраторы | ref-051 | `/control/admins/new` | нет | BLOCKED | создание админа — realm-as-code/identity процесс, не экран сервиса |
| 104 | Администраторы: профиль | Администраторы | ref-132, ref-183 (вариант) | `/control/admins/{sub}` | нет | BLOCKED | — |
| 105 | Администраторы: роли и матрица доступа | Администраторы | ref-160 | `/control/admins/roles` | нет (одна роль `control`) | BLOCKED | нужна модель ролей (§3) |
| 106 | Администраторы: активные сессии | Администраторы | ref-104 | `/control/admins/sessions` | нет | BLOCKED | Keycloak sessions admin API не экспонируется |
| 107 | Администраторы: журнал аудита | Администраторы | ref-186 | `/control/admins/audit` | нет единого audit log (есть booking events) | BLOCKED | нужен audit-контур сервиса |
| 108 | Администраторы: события безопасности | Администраторы | ref-165 | `/control/admins/security-events` | нет | BLOCKED | — |
| 109 | Настройки: системные | Настройки | ref-192 | `/control/settings` | нет (системные параметры); `/me/security/*` расширен на ROLE_control (API 1.75.0) | UI_IMPLEMENTED | композиция экрана по ref-192: карточка «Интерфейс» (persisted тема/язык), карточка «Сеанс и доступ» (аккаунт/окружение/выход), карточка помощи; доказательства: `design/verification/control/ref109_before.png`, `ref109_after.png` (2 круга). Сессионная часть: карточка «Сеансы и способы входа» — свои активные сеансы (текущий помечен, остальные можно завершить) и метаданные способов входа (password защищён серверно) на существующих /me/security эндпоинтах, расширенных на роль control (субъект всегда из токена); доказательства: `ref109_security_after.png`. Системные параметры из ref-192 (имя платформы, URL, часовой пояс, сессия/MFA) — нет backend-контракта, честная blocked-плашка на экране; полноценный слот — после контракта настроек |
| 110 | Настройки: заказы | Настройки | ref-170 | `/control/settings/orders` | частично конфиг сервиса (env) | NOT_STARTED | UI нет |
| 111 | Настройки: платежи | Настройки | ref-029 | `/control/settings/payments` | env (`ZANGAR_PAYMENTS_PROVIDER`/`_COMMISSION_BPS`) в `GET /control/system/status` (API 1.74.0) | UI_IMPLEMENTED | карточка статуса сервиса показывает провайдера и комиссию (bps) как read-only env-факты; runtime-правки комиссии нет и не имитируется Прямая оплата: вкладка «Режим оплаты» только для чтения (режим, провайдер, 0%, причины, почему онлайн недоступен) (`direct-mode-light.png`). |
| 112 | Настройки: уведомления | Настройки | ref-108, ref-169 (вариант) | `/control/settings/notifications` | нет | BLOCKED | каналов нет (§7) |
| 113 | Настройки: feature flags | Настройки | ref-092 | `/control/settings/feature-flags` | есть fixture-сервис feature-flags (не production) | BLOCKED | production-контракт флагов не утверждён |
| 114 | Настройки: справочники | Настройки | ref-133 | `/control/settings/dictionaries` | `GET /cities?lang=` (существующий публичный словарь) | BACKEND_INTEGRATED | карточка «Города платформы» в настройках (читаемый список активных городов, slug); остальные справочники — нет control-контрактов |
| 115 | Настройки: интеграции | Настройки | ref-173 | `/control/settings/integrations` | нет | BLOCKED | статус интеграций — по факту (§7) |
| 116 | Настройки: состояние сервисов | Настройки | ref-139 | `/control/settings/services` | `GET /control/system/status` (добавлен, API 1.69.0, 236 ops) | BACKEND_INTEGRATED | карточка «Состояние сервиса» в настройках: этот сервис (home-services) + живой ping БД + время проверки, с retry при ошибке; доказательства: `design/verification/control/ref116_after.png` (2 круга). Честно: агрегата по 12 сервисам из ref-139 нет — другие сервисы здесь не показываются и не имитируются |
| 117 | Настройки: техническое обслуживание | Настройки | ref-080 | `/control/settings/maintenance` | нет | NOT_STARTED | — |

\* Слот 050: иерархия категорий в API уточняется при реализации этапа каталога
(модель — плоский список категорий с полями; родительское поле проверяется по коду).

### Сводка по статусам на момент аудита

- `DONE` / `VISUAL_VERIFIED` / `E2E_VERIFIED`: **0** (нет скриншотов по этому пакету референсов).
- `BACKEND_INTEGRATED` (UI + реальный API работают, визуальная сверка с новым пакетом ещё не проведена): 001–004*, 016, 017, 025, 033, 037, 040, 043, 049, 067, 068, 070, 072, 073 (*001–004 — Keycloak-хостируемые шаги).
- `UI_IMPLEMENTED` (частично, без pixel-фиделити к новым референсам): 005–009, 015, 018–021, 028, 039, 042, 050–053, 055(частично), 058, 069, 071.
- `BLOCKED` (нужен backend/решение): 010–014, 024, 027, 029, 034, 045, 046, 054, 055, 057, 059–066, 075–079, 081–096, 097–108, 112, 113, 115.
- `NOT_STARTED`: остальные.

**Этап 2 (2026-12-15) — дизайн-система и навигация:** shell перестроен по §2: тёмный
фиолетовый sidebar (знак `ZangarMarkPainter`, 14 канонических разделов в порядке
референсов, сворачивание в иконок-рейл, активная фиолетовая пилюля), header с заголовком
раздела, theme-toggle и admin-чипом (ведёт в Настройки), drawer + primary-bottom-bar на
компактной ширине, сегмент «Споры | Поддержка» внутри объединённого раздела.
Разделы без backend (Финансы, Отзывы, Маркетинг, Аналитика, География, Администраторы)
показывают честное blocked-состояние (`BlockedScreen`) — статусы слотов остаются
`BLOCKED`. Локальные скриншоты shell: `apps/zangar_control/test/design_shots_test.dart`
(opt-in `ZANGAR_SHOTS`, canvas 1440×900 → 1672px); сверка с `ref-001/ref-060` — структура
sidebar/header соответствует, контентная pixel-фиделити экранов — следующие этапы.
Поиск по header и колокольчик из референсов не реализованы (нет backend) — не имитируются.

## 6. Зафиксированные отклонения и решения по противоречиям

1. **Auth.** Референсы показывают вход по email/телефону, SMS-код на телефон (ref-043) и
   восстановление по email/phone (ref-003). Реальная модель ZANGAR: Control — пароль + TOTP
   (MFA) через Keycloak в системном браузере; SMS OTP — только consumer flow (ADR-009).
   Реализуется существующий `zangar_identity` путь; кастомные auth-экраны по мокапaм не строятся.
   Шестизначный код в референсах сохранён как визуальный ориентир только для Keycloak-шага.
2. **Food-delivery вариант (ref-060 и подобные).** Sidebar/метрики про Курьеров, Рестораны,
   Доставки, Каталог и меню — элемент будущих направлений Super App. По ТЗ для MVP
   адаптируется под Home Services: Бизнес, Специалисты, Заказы услуг; метрики доставок
   заменяются заказами/оборотом/клиентами. Композиция dashboard (периоды, KPI, динамика,
   donut статусов, топ городов, новые заказы, карта) сохраняется.
3. **Логотип.** Ряд auth-вариантов использует букву «Z» как логотип. Канонический знак —
   фирменный абстрактный марк в скруглённом квадрате из sidebar-референсов (`ref-001`);
   рисуется программно в `zangar_design`, буквой Z не заменяется.
4. **Создание/редактирование услуги из Control (ref-117/175).** По доменной модели услугу
   создаёт партнёр (Business); Control модерирует (активация/featured). Полная форма создания
   из референса не реализуется без смены контракта — слоты 054/055 `BLOCKED` с этим обоснованием.
5. **Действия Control над заказами (перенос/отмена, 045/046).** State machine принадлежит
   Business/Consumer/Pro; перенос и отмена из Control контрактом не предусмотрены → `BLOCKED`,
   а не изображаются фейковыми кнопками.
6. **OTP.** Шесть цифр — серверная длина Keycloak; четыре ячейки на мокапах не воспроизводятся
   (правило AGENTS.md).

## 7. Блокеры внешних интеграций и backend (не останавливают остальные этапы)

- Платежи: PSP не подключён; DEV — `MockPaymentProvider` (явно помечен, fail-closed в prod).
  Финансы (061–066): нужен control read-контракт платежей/выписок; реальные выплаты не имитируются.
- SMS/push/email: отсутствуют продовые провайдеры; рассылки (087, 112) — `BLOCKED`, mock помечается.
- Карты: `kunde_maps_sdk` подключён (карта заказа); карта активных заказов (047) и зоны (099) — нужен backend-список с координатами/зонами.
- Object Storage: изображения категорий/баннеров — upload-контракт есть; галерея услуг из Control (057) — нет.
- География: города — конфиг сервиса (`me/geo/cities`); admin CRUD зон/городов нет.
- Администраторы/сессии/аудит: Keycloak admin plane закрыт edge-secret и не является API приложения; нужен отдельный утверждённый контур (Identity platform), не экран-муляж.

## 8. План этапов (соответствует ТЗ §15)

1. Аудит и матрица — этот документ. 2. Дизайн-система и навигация (sidebar/header по §2,
14 разделов, breadcrumbs, web deep links). 3. Авторизация и разрешения (фактическая модель §3,
access-denied экран). 4. Главная. 5. Клиенты. 6. Бизнес. 7. Специалисты. 8. Заказы.
9. Каталог. 10. Финансы. 11. Споры и поддержка. 12. Маркетинг. 13. Аналитика. 14. География.
15. Администраторы. 16. Настройки. 17. Полная визуальная проверка (скриншоты на 1920×1080,
1440×900, 1366×768, 1280×800, 1024×768; светлая/тёмная; RU/KK/EN). 18. Сквозное E2E.
19. Финальная сборка (web + DEV APK Control).

Каждый этап: отдельная ветка → реализация + тесты → PR → CI green на head → squash-merge →
обновление этой матрицы и `NEXT_TASK.md`. Экран получает `VISUAL_VERIFIED` только после
фактического сравнения скриншота с референсом; `DONE` — по критериям ТЗ §17.

## 9. Приложение: покрытие кандидатов

Все 104 файла пакета (102 кандидата + 2 легаси) распределены по слотам таблицы один раз;
повторные упоминания — только семантические дубли/варианты одного слота:

- Auth: ref-034→001, ref-043→002, ref-040→003, ref-003→004, CTRL-002+ref-055→005.
- Главная: ref-060→006 (вариант-противоречие), ref-148→007, ref-068→008.
- Клиенты: ref-130→009.
- Бизнес: ref-039, ref-061→020; CTRL-001→025.
- Специалисты: ref-121→027, ref-025+ref-142→028, ref-053+ref-083→029, ref-070+ref-168→030,
  ref-179→031, ref-172→032, ref-112→033, ref-078→034, ref-006→092 (аналитика специалистов).
- Заказы: ref-062+ref-164→036, ref-004+ref-100→038, ref-016+ref-101→039, ref-101→040–044 (tabs),
  ref-001→041, ref-109+ref-123→043, ref-046→045, ref-147→046, ref-063→047.
- Каталог: ref-106→049/053, ref-011→050, ref-194→052, ref-117→054, ref-175+ref-187→055,
  ref-095→057, ref-045→058, ref-027+ref-102→059.
- Финансы: ref-096→061, ref-031→062, ref-018→064, ref-033+ref-143→065, ref-082→066.
- Споры/поддержка: ref-181→067, ref-019→068, ref-161→069, ref-176→070, ref-127→071,
  ref-177→072, ref-030→073, ref-190→074.
- Отзывы: ref-090→076, ref-120→077, ref-125→078, ref-157→079, ref-124→080.
- Маркетинг: ref-180→081, ref-137→082, ref-166→083, ref-074→084, ref-193→085, ref-010→086, ref-171→087.
- Аналитика: ref-128→088, ref-163→089, ref-134→090, ref-085+ref-156→091, ref-006→092,
  ref-178→093, ref-067→095, ref-144→096.
- География: ref-182→098, ref-007→099, ref-149→100, ref-091→101.
- Администраторы: ref-129+ref-188→102, ref-051→103, ref-132+ref-183→104, ref-160→105,
  ref-104→106, ref-186→107, ref-165→108.
- Настройки: ref-192→109, ref-170→110, ref-029→111, ref-108+ref-169→112, ref-092→113,
  ref-133→114, ref-173→115, ref-139→116, ref-080→117.

Слоты без референса («нет» в таблице): 010–014 (карточка клиента и вложенные), 019 (услуги
компании отдельным экраном), 022–024, 026 (глобальный список специалистов), 035, 048
(отдельный экран оплаты), 051 (форма — по ref-194), 056, 063 (отдельный список возвратов),
075 (действие), 094 (финансовая аналитика отдельным экраном), 097 (список городов).

Finance extension — lib/ui/commercial.dart opens from the HTTP finance screen. Rate revisions and cohort reconciliation. See docs/payments/evidence/commercial-light.png and commercial-dark.png. Requires backend and authorized finance_admin role for writes. Device verification pending.

## R9 Control estimate tab

All seven order and dispute captures matched baseline byte for byte in both rounds. Compared estimate rows, status and total with refs 001 and 101 each round. The isolated fixture omits the sidebar. Existing read-only actions remain unchanged.

## R9 — Control overview

Four desktop captures covering default, month, dark and Kazakh matched the original PNGs in both rounds. Reviewed ref 060 navigation, KPIs, charts and queues. Sparse fixture data leaves chart areas empty. These comparisons do not validate live data or a device build.

## Finance presentation

Reviewed slots 061–066 against the payment, refund, payout and export fixtures. Nine PNGs identical in both rounds. Existing fixture data and density differences from references remain.

## Control support

Compared slots 072 and 073 with refs 177 and 030 twice. Queue and reply fixtures matched baseline exactly both times. Existing content and layout differences from reference designs remain.

## Direct Payment Mode (`docs/payments/DIRECT_PAYMENT.md`)

Доказательства: `design/verification/control/direct-*.png` (headless harness, `test/direct_payment_shots_test.dart`, тестовые данные; не DEV и не устройство). Сравнение с ref-096 и ref-031 в два круга; круг 1 исправил обрезанную подпись открытых возвратов, дублирующее «Способ оплаты» у возврата, растянутый бейдж режима и обрезанную подпись суммы в споре. Статусы строк не повышались.

Отклонения от референсов (намеренные):

- ref-096: вместо вкладок комиссий, выплат и эквайринга — платежи, ручные возвраты, сверка, отчёты, режим оплаты; нет колонки комиссии и стрелок динамики (комиссия 0%, данных о динамике в контракте нет).
- ref-031: нет «Зачислено на баланс», ID платёжной системы, IP и источника клиента, PDF-чека, имени и телефона клиента — в контракте этих данных нет или деньги идут мимо ZANGAR; фискальный чек выдаёт бизнес.
- ref-029: переключателей и редактирования комиссии нет — режим меняется только настройкой сервера с разрешения владельца.
- ref-176: сумма в решении — это запрос бизнесу вернуть деньги, а не перевод из ZANGAR.

## Realtime deviation, 2026-12-27
Order detail shows the master's shared position (update time, accuracy, open in maps) under the address. No owner reference for this block and no screenshot comparison; status unchanged.

## Database Infrastructure (ADR-024 stage 8, 2026-12-29)

Section `tab-infrastructure` (before Settings): shards, city routes, city migration history and audited registry changes,
read only. **No owner design reference exists**; it follows the Control list screens (`ZTable`, `ZCard`, `ZStateView`,
violet shell), so it has no reference fidelity status. Visible only to an operator with `ORDERS_READ` (fails closed
while the profile is unknown); reading is decided by the registry service (`ZANGAR_REGISTRY_READERS`, empty).
States: not connected, no access, unavailable, empty. Web uses the BFF pass-through (`ZANGAR_FEATURE_FLAGS_URL`, off
when unset), Android the optional dart-define of the same name. Captures (test fixtures, not registry data):
`docs/control/captures/ctrl-db-infrastructure-*.png`, `test/database_infrastructure_test.dart`. Not deployed.
