# Control — текущий экран

**Батч B1 (P0 Auth, 001–005) завершён локально; идёт B2 (006–008, затем 102–108).**

| № | Состояние |
|---|---|
| 001 Вход | локально выровнен (2 раунда), `signin-001-*.png` |
| 002–004 | KEYCLOAK_HOSTED: решение в матрице (ADR-009, 6-значный OTP) |
| 005 Доступ запрещён | локально выровнен (2 раунда), `access-denied-005-*.png`; «Обратиться к администратору» не реализован — нет подтверждённого канала, остались «Настройки» |

Проверки: `flutter analyze` чисто; `flutter test` apps/zangar_control 108 passed, 67 skipped (после слияния с main b5223ca). Не выполнено: CI на PR #741, DEV capture, пересъёмка тёмной темы/KK/EN для 005.

## B2: разбор референсов (2026-12-21, открыты изображения)

**Исправление соответствия (image content wins, AGENTS.md):**
- `ref-068.png` — это **Центр событий** (сайдбар с «Центр событий 12», KPI «Требуют внимания / Новых событий / События за 24 часа / Стабильность сервисов», категории, лента, панель «Детали события»), а не «Требуют внимания» (008). Слот 008 референса не имеет; в CONTROL_AUDIT.csv он указан ошибочно.
- `ref-148.png` — второй вариант Центра событий (KPI Все/Критические/Предупреждения/Информационные, вкладки, «Важно сейчас», «События за 7 дней»). По правилу «первый вариант побеждает» каноном 007 считать ref-148 (канонический sidebar с «Главная/Платформа», шапка с поиском), ref-068 — альтернатива.
- `ref-060.png` — food-delivery вариант Dashboard (курьеры, рестораны, доставки, «Активные доставки на карте», «Новые заказы» с фото еды); не канон. Home Services не имеет доставок и курьеров, поэтому KPI «Доставки», блок курьеров и фото блюд **не переносятся** (запись отклонения). Остальная композиция (период-чипы, KPI, динамика, статусы, оперативные показатели, топ городов, новые заказы) переносится.

**006 Dashboard — расхождения с ref-060 (текущий `ctrl-overview-month.png`):**
- major: нет «Оборот» (деньги) и дельт к прошлому периоду; нет «Оперативных показателей» (среднее время, доля своевременных, средняя оценка); нет «Топ городов по заказам»; нет селектора города в шапке; блок очередей вместо «Новых заказов (онлайн)» с суммой.
- minor: шапка (поиск/колокольчик/город) и тёмная фиолетовая шапка заголовка, подпись «Главная» вместо «Главная панель».
- Данные, которые уже есть в API (`GET /control/dashboard`): заказы по периодам, статусы, клиенты, бизнес, очереди. Нужны новые поля backend: оборот (сумма завершённых заказов по периоду), топ городов, среднее время выполнения, доля своевременных, средняя оценка. Города в заказах есть (география, слот 097) — проверить колонку city в `booking_request` до реализации.

**007 Центр событий:** backend-ленты событий платформы нет (есть только события по одному заказу). Нужна сквозная лента: агрегат из событий заказов, споров, заявок на подключение, поддержки, платежей — серверная пагинация, фильтры типа/важности, признак прочитано (per-admin). Это крупная backend-задача (миграция + контроллер + RBAC + аудит чтения) и её нельзя проверить локально (Gradle недоступен, B8 в BLOCKERS), поэтому делается отдельным малым PR с проверкой в CI Home Services.

## DEV-проверка B1 (2026-12-22)
- #741 смержен (d15ccc5); Control app на main зелёный (один re-run emulator smoke из-за сбоя adb/эмулятора).
- `dev-app-login-capture.yml` (role=control, APK run 50968194008): первые запуски падали не из-за Control, а из-за скрипта: общее поле +7 содержит только национальные цифры и обрезает набор `+7…` до 10 цифр. Исправлено в #745, #746, #747 (скрипт вводит национальную часть). Run **50973836452 — success**, снимки `design/verification/control/dev-50973836452-control-home*.png`. Первый после холодного старта запрос кода вернул «нет соединения» (DEV home-services просыпается ~30 с на Render); после прогрева прошло. SMS-лимит 5/час на номер учтён, повторов цикличных нет.
- Реальные данные на DEV: заказов сегодня 0, клиентов 22, бизнес 27, требуют внимания 9, открытых споров 1.
- **Найдено на устройстве (Pixel 6 профиль, 1080 px):** на Главной ряд чипов периода обрезан и перекрыт датой («Yesterday22.12.2026», «7 дней»/«30 дней» не видны); подпись нижней вкладки «Disputes & support» переносится на две строки. **Исправлено** в этом PR: на compact чипы идут отдельной прокручиваемой строкой, дата и обновление — ниже (регрессионный тест `test/dashboard_compact_test.dart`, 360 dp). Подпись вкладки «Disputes & support» остаётся открытой (006). Визуальный «after» на устройстве — после следующего DEV-capture; локальный рендер в этой среде давал шрифт-заглушку, поэтому как evidence не засчитан.
- Back на устройстве не проверялся (только widget-тесты).

## Следующий шаг
1. Дождаться CI по #741 → merge (если рулсет позволяет) → DEV capture control.
2. Малый PR: backend `GET /control/dashboard` — оборот, топ городов, средняя оценка, доля своевременных (после проверки колонок); затем Flutter 006 по ref-060 без доставок/курьеров.
3. Малый PR: backend ленты событий + экран 007 по ref-148.


## 006 Dashboard — Flutter (2026-12-22)
- Подключено `GET /api/v1/control/dashboard/insights` (#776, ещё не проверен на DEV: нужен деплой home-services). Новые карточки под очередями: **Оборот** (сумма settled-платежей за период минус возвраты, ₸), **Средняя оценка** (опубликованные отзывы, при их отсутствии — «Нет оценок за период»), **Топ городов по заказам** (5 строк с барами). При недоступности API — «Не удалось загрузить», без выдуманных цифр.
- Уже были и совпадают с ref-060 по составу: период (Сегодня/Вчера/7/30), Заказы, Клиенты, «требуют внимания», динамика заказов, статусы, последние заказы.
- **Честные отклонения от ref-060** (нет данных в контракте или вне продукта): «Доставки», «Курьеры», «Рестораны и магазины», карта активных доставок, «Среднее время» и «Доля своевременных» (нет полей в API), стрелки +/-% у оборота (нет предыдущего периода в insights), селектор города и колокольчик в шапке.
- Evidence: widget-тесты `dashboard_insights_test.dart` (формат денег, запрос/разбор, данные, отсутствие данных); визуальный «after» с DEV ожидается после деплоя бэкенда и нового APK. Статус 006 не повышен.


## 007 Центр событий — Flutter (2026-12-22)
- Экран открывается кнопкой «Центр событий» на Главной (pushed-страница во вложенном Navigator: системный Back возвращает на Главную, тест `events_test.dart`). Отдельный пункт меню не добавлен: в ref-148 это подстраница Главной («Главная › Центр событий»), а `control_shell.dart` уже превышает лимит размера.
- Данные: `GET /api/v1/control/events` (#784, на DEV ещё не проверен — нужен деплой): 4 счётчика по важности, вкладки (Лента/Критические/Предупреждения/Подтверждения/Информационные), период (Сегодня/7/30 дней), список с иконкой/названием/типом/временем/важностью, пагинация (50), обновление, Loading/Empty/Error+Retry, RU/KK/EN. Неизвестный код события показывается как «Событие по заказу», никогда как сырой ключ.
- **Отклонения от ref-148:** нет трендов (+12%, +3) у счётчиков (нет предыдущего периода); нет блока «Важно сейчас», донат «События за 7 дней», вкладок «Подтверждения/Системные» как отдельных сущностей, «Настройки уведомлений», поиска по событиям и сортировки — в API нет соответствующих полей; системные события (сбои интеграции, нагрузка API) не собираются, об этом сказано на экране. Меню «⋯» у строки не добавлено (нет действий).
- Evidence: widget-тесты (клиент, данные, фильтры, пагинация, empty/error/retry, Back). Визуальный DEV-снимок — после деплоя бэкенда и нового APK; статус 007 не повышен.


## DEV 2026-12-22: деплой insights/events и реальный снимок
- Home Services DEV: БД-migrate (run 51024812705) и deploy по digest образа main f0efb0f (run 51025324790) — success; в образе `GET /control/dashboard/insights` (#776) и `GET /control/events` (#784).
- DEV capture role=control, APK run 51024578057 (main 90df3e8), capture run 51026508471 — success: `design/verification/control/dev-51026508471-control-home-events-entry.png`. На реальном устройстве подтверждены: вход, Главная с реальными числами (0 заказов сегодня, 22 клиента, 27 бизнесов, 9 требуют внимания), кнопка «Event center» (007) на Главной.
- **Не подтверждено визуально:** карточки Оборот/Рейтинг/Города (ниже первого экрана) и сам экран Центра событий — capture-скрипт снимает только верх Главной, прокрутки/перехода нет. Статусы 006/007 не повышены. Следующий шаг: расширить `scripts/dev-login-capture.py` режимом control (прокрутка Главной + открытие Центра событий; изменение вступит в силу после merge).
- Нижняя вкладка «Disputes & support» переносилась на 2 строки (видно на снимке): в нижней панели теперь короткая подпись `…Short` (Споры / Даулар / Disputes), в меню — полная.


## DEV capture 2026-12-22 (run 51049863196, APK run 51024578057): 006 / 007 round 1
Снимки: `design/verification/control/dev-51049863196-control-{dashboard-insights,event-center,orders}.png`.
| # | Экран | Расхождение | Важность | Статус |
|---|---|---|---|---|
| 1 | 007 | Плитки счётчиков по одной в строке на телефоне (200 dp фикс.), ref-148 — ряд из 4 | major | исправлено: 2×2 на телефоне, тест `events_test.dart` |
| 2 | 006 | Карточка «Статусы заказов» сжата по центру на узком экране (Column без stretch) | major | исправлено: `CrossAxisAlignment.stretch` |
| 3 | 007 | Строка периода могла переполняться на 360 dp | minor | исправлено: Wrap |
| 4 | 007 | Реальные данные: 68 событий (0/11/9/48), «Спор решён» и др. с типом и временем — работает на DEV | — | подтверждено |
| 5 | 006 | Оборот/Рейтинг на снимке выше прокрутки, видны «Топ городов: нет заказов за период» (честное отсутствие) | — | честно |
Раунд 2 (после фикса) — следующий DEV-capture на новом APK; статусы 006/007 не повышены до этого.

**Раунд 2 (DEV capture 51058475017, APK run 51054948174, main dc0daf5):** `design/verification/control/dev-51058475017-control-{dashboard-insights,event-center,orders}.png`. Подтверждено: плитки 2×2, период в одну строку, карточка «Order statuses» на всю ширину, нижняя вкладка «Disputes» в одну строку, реальные события (Dispute resolved/opened, Review left, Work finished). Остаточные отклонения от ref-148/ref-060 — только по отсутствующим в API данным (см. выше). 006 и 007 → PARTIALLY_IMPLEMENTED (не DEV_VERIFIED: нет проверки тёмной темы и десктоп-раскладки на DEV). Capture-попытка 51057380819 упала на «No connection to the server» (холодный старт DEV), повтор 51058475017 успешен.


## Specialists 026-035 and Reviews 076-080: design-fidelity round (2026-12-22, branch claude/control-spec-reviews-*)
Status ceiling for this round: IMPLEMENTED_UNVERIFIED. No DEV capture was possible from this session; the lead runs the DEV capture after merge. Evidence used: real DEV phone captures (EN, light+dark) `control-sec-specialists[-dark].png`, `control-sec-reviews[-dark].png` as "before", owner references opened one by one. No side-by-side "after" capture exists yet, so no slot is raised.

### Reference inventory and slot-to-image truth
- **026 list**: `ref-121.png` is in fact the *applications queue* ("Заявки на подключение специалистов": tabs New/On review/Approved/Rejected, filters, table with photo, city, application date, Approve/Reject, export, invite). The image content wins: it is the reference of 027, not of the registry list. The list implementation keeps the registry (KPI, search, link filter, table/cards); there is no separate image of the registry.
- **028 profile** `ref-025.png`: hero (photo, name, specialisation, Active/Verified/ID badges, rating, orders, success %), buttons Edit/Block/Deactivate, tabs (General, Orders, Rating, Schedule, Documents, History), contact data, metrics, skills, company binding, schedule, verification documents, extra info.
- **076** `ref-090.png`: title + "Total" pill, five KPI cards (avg + 30-day delta, total, positive, neutral, negative with %), tabs with counts (All/Published/On moderation/Hidden), filter row (service, specialist/company, rating, status, period, search), table (checkbox, text with avatar, client + order, service + performer, date, stars, status, eye / more), page-size + numbered pagination, Export.
- **077** `ref-120.png`: moderation workplace: tabs On review/Complaints/Approved/Hidden/Rejected, reason filter, per-row Approve/Hide/Reject, bulk bar, sort.
- **078** `ref-125.png`: "Review R-000872" + status badge + prev/next, author + stars + date + channel, text, photo thumbnails (+N), service/order/specialist/business strip, replies thread, moderation card (status select, Edit, Hide, Delete) and moderation history timeline.
- **080** `ref-124.png`: platform rating with delta, KPI row with % shares, 5-star distribution bars, rating/review-count trend chart, top performers, per-category table, donut by order outcome, period/city/category filters.

### Discrepancy tables
**026 list (phone capture)**
| # | Discrepancy | Severity | Decision |
|---|---|---|---|
| 1 | KPI row scrolls sideways; "Linked" card is cut and "Unverified" is off-screen | major | fixed: three equal tiles in one row on compact (`SpecialistKpiRow`), cards on wide |
| 2 | Subtitle clipped to one line ("document v…") | major | fixed: line budget from `sectionSubtitleLines`, wraps to two |
| 3 | In-page title switch at 900 dp while the shell switches at 960 dp (double title 900-959) | minor | fixed: `isShellCompact` |
| 4 | Card has no affordance for opening (no chevron) | minor | fixed: chevron, decorative avatar excluded from semantics |
| 5 | Photo, city, application date/status, Approve/Reject, tabs with counts, export, invite | blocker for 027 only | not drawn: BACKEND_MISSING (no application entity) |

**028 / 029 / 033 / 034 / 035 profile (was a flat fact list in a card)**
| # | Discrepancy | Severity | Decision |
|---|---|---|---|
| 1 | No hero (avatar, name, specialisation, badges) | major | fixed: hero card with initials avatar, specialisation, company, phone, verification/restriction/on-shift badges |
| 2 | One long card; company binding, controls, history, schedule not grouped | major | fixed: separate titled cards, two columns from 760 dp, stacked on phone; headings carry header semantics |
| 3 | Link form only inside the facts card | minor | fixed: lives in the company card, hidden once linked |
| 4 | Photo, e-mail, city, last activity, skills, document list/status, extra info, rating/orders/success % counters in hero, Edit/Block/Deactivate buttons, tabs | major | not drawn: BACKEND_MISSING. Block = existing restriction switch (027-adjacent ADR-011 rules unchanged); rating stays a drill-in to the performance screen |
| 5 | Back button had no tooltip | minor | fixed |

**076-078 reviews**
| # | Discrepancy | Severity | Decision |
|---|---|---|---|
| 1 | KPI summary (average, total, positive/neutral/negative) only on screens >=1400 dp; phone shows none | major | fixed: compact card on phone with average, total, proportional sentiment bar and three counts from `GET /control/reviews/summary`; five cards on desktop; retry when the summary fails |
| 2 | Rating filter shows only a star, selected value invisible | minor | fixed: shows "All"/"4" next to the star |
| 3 | Detail header says only "Review details" | minor | fixed: "Review details <order>" with publication badge, prev/next, Back |
| 4 | Detail stars/avatar without semantics | minor | fixed: "4/5" label, decorative avatar excluded |
| 5 | Tabs with counts, period/service/performer filters, page size and numbered pages, client name+ID, avatar initials, channel, export | major | not drawn: BACKEND_MISSING (summary has no published/pending/hidden counts; list has no period/service filters; author hidden by contract) |
| 6 | Criteria shown as Chips that look like filter chips | minor | kept, recorded |
| 7 | Reject/Hide as separate states, reasons, complaints, bulk bar (077); replies, edit, delete (078) | major | not drawn: BACKEND_MISSING |

### 079 / 080
- **079 complaints**: no complaint entity or endpoint; not implemented, not faked.
- **080 analytics**: `GET /control/reviews/summary` returns only `total, average, positive, neutral, negative` (no per-star distribution, period, trend, top performers, categories, outcome split). The only honest distribution is the three-way sentiment split, which is now drawn as the bar in the summary card. A separate analytics screen was not built (no data for 5 of 6 blocks, and the section has no navigation entry that this task may edit).

### Code structure
`reviews_screen.dart` 782 -> 591 lines (still above the 500 target: list card + toolbar + pager remain) (table, detail and summary extracted to `review_table.dart`, `review_detail_view.dart`, `review_summary_strip.dart`); `specialists_screen.dart` 732 -> 334 (list views and profile extracted to `specialist_list_views.dart`, `specialist_profile.dart`).

### Tests
`test/review_design_test.dart` (phone/desktop summary, empty, retry, dark/KK/RU, rating label, detail header/Back), `test/specialist_profile_test.dart` (counters inside 360 dp, hero/company/controls in 3 locales/themes/widths, restriction toggle), existing `reviews_test.dart` / `specialists_test.dart` adjusted for the new header text and scrolling.

## Control backend workstream (catalog, specialists, reviews, geography, support SLA)

Backend now exists (OpenAPI 1.94.0); screens previously `BACKEND_MISSING` can be wired by the lead. Flutter clients are new files only; not wired.

| Slots | Endpoints | Flutter client |
|---|---|---|
| 054, 055, 060 | `POST /control/services`, `GET/PUT /control/services/{id}`, `GET/PUT /control/services/{id}/attributes` | `lib/catalog/service_editor_api.dart` |
| 027, 032 | `GET /control/specialist-requests`, `POST .../{id}/decision`, `GET /control/specialist-services`, `PUT /control/specialists/{id}/services/{offerId}` | `lib/specialists/specialist_requests_api.dart` |
| 028 | `GET/PUT /control/specialists/{id}/profile`, `PUT .../active` | none yet |
| 079, 080 | `GET /control/review-complaints`, `POST .../{id}/decision`, `GET/POST /control/reviews/{id}/replies`, `GET /control/reviews/analytics`, list filters `from/to/offerId/specialistId`, publication `reason`; Business intake `POST /partner/reviews/{id}/complaints` | `lib/reviews/review_insights_api.dart` |
| 099, 100, 101 | `/control/geo/zones` (list/create/get/put), `/control/geo/districts`, `GET /control/geo/coverage` | `lib/geo/geo_api.dart` |
| 074, 075 | `GET /control/support/queue`, `GET /control/support/sla`, `PUT /control/support-requests/{id}/assignment`, `.../priority` | `lib/support/support_sla_api.dart` |

Honest deviations from the references: no subcategory (only category); no specialist photos; no review author names (consumer identity is never exposed); no "on moderation" service state; review outcome analytics expose only `withDispute`; specialist documents are listed but their intake belongs to the Pro app (table `specialist_document` is empty until it exists); geography coverage is derived from zone configuration and orders with coordinates, not invented; zone polygons have no city bounding box because `city` has none. Verified: backend integration tests ran locally against PostgreSQL 16 (full `./gradlew test` passed on the geography branch). Not verified: Flutter code (no SDK in the session), real DEV behaviour, screenshots.
