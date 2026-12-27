# Control — текущий экран

## 2026-12-24: списки Finance, Disputes, Administrators (061, 063, 064, 067, 102)
Сверены с ref-096, ref-018, ref-181, ref-129 на серверном пути (`FinanceApi`, `DisputeCasesApi`): общая таблица в карточке с фильтрами и постраничным футером (`lib/ui/table/`), KPI во всю ширину, экспорт споров CSV. Захват: `test/list_shots_test.dart`. Отклонения — в SCREEN_STATUS_MATRIX.md. Карточки платежа (062, ref-031) и спора (068, ref-019) сверены визуально, не менялись. Открыто: DEV-захват после мержа; backend-поля (сумма в строке спора, экспорт операторов).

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

## Clients / Business / Specialists / Orders sections pass (2026-12-23, IMPLEMENTED_UNVERIFIED)
Before: DEV captures `control-sec-{clients,business,specialists}` (phone, EN) and, for Orders, the older `dev-51058475017-control-orders.png` (no current Orders capture). After: local headless renders with fake data, `design/verification/control/sections-{clients,business,company,orders}-after-local-phone-en.png` (two rounds; round 1 fixed the company card value/team alignment). No DEV capture after the change; statuses not raised.

| Slot | Discrepancy | Severity | Resolution |
|---|---|---|---|
| 009 | KPI strip clipped on phone (ref-130 shows all tiles) | major | 2-column grid (`KpiGrid`) |
| 009 | ref-130 has a «Blocked» tile | major | added from `GET /control/clients/blocked` total; hidden without `CLIENTS_READ` |
| 009 | search hint truncated by an always-visible reset icon | minor | reset shown only when a filter/sort/query is set |
| 009 | fixed header leaves no list room with the keyboard open | major | below 700 dp header and KPI scroll with the list |
| 009 | photos, phone, registration date, city filter, export, add client, KPI deltas/sparklines, row actions | major | not in the contract; absent |
| 015 (no PNG) | third KPI alone in its row, «Total compani…» truncated | minor | lone tile spans the row, equal heights, two-line labels |
| 018 (ref-039) | company card was an `AlertDialog`; the reference is a full screen | major | full page with header, facts, team, actions (`CompanyCardScreen`) |
| 018/020 | company ID, verified mark, tabs, invitations, roles, employee phone/date/search | major | not in the contract; absent |
| 026-035 | no new list discrepancy beyond those recorded earlier | - | unchanged (route name added to the profile page) |
| 036/037 | paged-view KPI tiles scrolled sideways, second tile clipped | major | same `KpiGrid` |
| 039 | repeated push/link could stack the same order twice | minor | order pushes carry `DestinationRouter.keyOf` (`ControlDestination.orderRoute`) |

Limits: the dedupe observer watches the root navigator only, so it covers the phone layout, not pushes into the wide layout's per-section navigators. Detail pages 039-048 and 028-035 and the client card 010-014 were not re-compared in this pass. City is shown as the raw server code (`almaty`).


## DEV-захват разделов 2026-12-24 (APK run 51517959043, capture run 51520168657)
Снимки: `design/verification/control/dev-51520168657-*.png`, light и dark. Просмотрены только light; это не попиксельное сравнение с референсами.
- Режим обслуживания грузится после выдачи runtime-прав (#898, DB run 51517233110).
- Финансы и споры: «Not enough permissions», администраторы недоступны — B-RBAC-DEV. Снято 2026-12-24: роль выдана, все три раздела открываются (run 51636212760).
- Заглушка «Администраторов» утверждала, что API нет; заменена на сообщение о нехватке прав.
- Остальные разделы показывают данные DEV.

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


## Finance 061-066 и Analytics 088-096: fidelity-проход (2026-12-22)
Референсы открыты изображениями (ref-096, 031, 018, 033, 082; ref-128, 163, 134, 085, 006, 178, 144). Реальные DEV-снимки «до» (phone, EN, light+dark): `control-sec-finance[-dark].png`, `control-sec-analytics[-dark].png` (cap5). Снимки «после» — локальный headless-захват (`test/support/shot.dart`, 400 dp): `design/verification/control/{fin061,fin066,ana088}-after-local-phone-en.png`. DEV-capture выполняет lead после merge; статусы НЕ повышены выше IMPLEMENTED_UNVERIFIED. Референсы — десктопные макеты; на телефоне сохраняются состав и иерархия блоков, не сетка.

### Сквозные решения
- Одна денежная функция `formatTenge(int?)` (`lib/ui/amount_format.dart`): NBSP-группировка, неразрывный пробел + `₸` в конце, `—` для null; заменены `financeMoney` (finance_display) и `_money` (analytics_screen). Тест `test/amount_format_test.dart`. Знак `₸` в референсах стоит ПЕРЕД суммой; в приложении везде суффикс (как OverviewInsights/Orders) — kept deviation, minor.
- `analytics_screen.dart` 779 -> 208 строк; вкладки в `lib/ui/analytics/` (overview 260, people 160, services 60, finance 45, charts 353).
- Общая вкладка `SectionTab` (`lib/ui/section_tab.dart`): Semantics selected, 48 dp цель.

### 061 Платежи и транзакции (ref-096)
| # | Расхождение | Важность | Решение |
|---|---|---|---|
| 1 | KPI «Сумма платежей» брал `gmvTenge` леджера (только завершённые заказы): на DEV «0 ₸» рядом с двумя успешными платежами по 2 500 | blocker (ложный показатель) | KPI «Оплачено» и «Возвращено» теперь суммы загруженного списка (оплаченные статусы / refundedTenge); леджер вынесен во вкладку «Отчёты» |
| 2 | В строке нет даты/времени (в ref-096 — первая колонка) | major | дата под названием, слева от бейджа статуса; сумма вправе с FittedBox (нет переполнения при 200%) |
| 3 | Дельты KPI (+14,2%), фильтр периода, пагинация «1–8 из N», вкладки «Комиссии/Выплаты бизнесу», тип операции/«Сторона» | major | BACKEND_MISSING / нет данных: не имитируется; под списком явная сноска «последние 500» |
| 4 | Чекбоксы и меню строки «⋮» | minor | нет массовых действий в контракте — не добавлены (мёртвых контролов нет) |
| 5 | Двойной заголовок «Finance» (shell + раздел) | minor | shell вне моей зоны (control_shell.dart) |

### 062 / 063 Детали платежа, возвраты (ref-031, ref-029)
Детали уже открываются полным экраном с Back (аудит «диалог» устарел). Расхождения, оставленные честно: нет блока «Участники платежа» (контракт не отдаёт личность клиента — осознанно), таймлайна статусов (есть «Движения по оплате» из settlement), метода оплаты/IP/источника, «Оформить возврат» и «Скачать чек PDF» (действие возврата требует отдельного audited-этапа). Возвраты — сегмент списка (ref-029 — настройки платежей, не возвраты).

### 064 / 065 Выплаты партнёрам и детали (ref-018, ref-033)
| # | Расхождение | Важность | Решение |
|---|---|---|---|
| 1 | Детали выплаты — AlertDialog, в ref-033 полноэкранная страница | major | `showPartnerAccrual` открывает полноэкранный маршрут с Back (`fin-payout-back`), ширина до 980 dp; тест |
| 2 | Банковские реквизиты, БИН/ИИН, статусы перевода, «Повторить выплату», «Создать выплату», акт/выписка | blocker для 1:1, BACKEND_MISSING | нет payout-сущности; это моделируемые начисления, честная пометка остаётся |

### 066 Отчёты и экспорт (ref-082)
Раньше: только диалог CSV. Теперь вкладка «Отчёты» (`finance_reports.dart`): KPI леджера (оборот расчётов / после возвратов / комиссия / возвраты / к выплате партнёрам — `GET /control/payments/totals`), график оплат по дням и таблица «по дням» с итогом из загруженных платежей (даты без `createdAt` пропускаются). Нет: произвольный период, фильтры тип отчёта/город/категория, структура дохода (donut по категориям нужен категорийный срез платежей), запланированные отчёты, XLSX/PDF — BACKEND_MISSING. CSV-экспорт платежей остаётся в шапке «Платежи».

### Analytics 088-094
| # | Слот | Расхождение | Важность | Решение |
|---|---|---|---|---|
| 1 | 088/089 | «Заказы по категориям» — полоски вместо donut с итогом в центре (ref-128/163) | major | donut+легенда (top-5 + «Прочие»), итог заказов в отверстии; то же для статусов |
| 2 | 089 | Нет блока «Последние заказы» (ref-163) | major | карточка 5 последних заказов: номер, услуга, дата, статус |
| 3 | 088 | KPI: нет «Отменено» и «Партнёры и специалисты» | major | добавлены (доли из выборки; компании/специалисты из списков) |
| 4 | 088 | График без шкалы | minor | подпись «Пик за день», semantic-label графика |
| 5 | 088-094 | Панель периода, «Все города», переключатель Заказы/Выручка, дельты к прошлому периоду, карта, пользователи | blocker для 1:1, BACKEND_MISSING | честная сноска `ana-no-period` на всех вкладках |
| 6 | 090 | Динамика/активность/сегментация/удержание клиентов, KPI «Новые», «Отток» | major, BACKEND_MISSING | остаются KPI выборки + топ клиентов |
| 7 | 091 | Динамика числа компаний, статусы модерации, сегментация по выручке | major, BACKEND_MISSING | остаются списковые агрегаты |
| 8 | 092 | Рейтинг специалистов, выручка, загрузка (ref-006) | major, BACKEND_MISSING | нет метрик специалиста в API |
| 9 | 093 | Топ услуг, выручка по категориям, таблица услуг | major, BACKEND_MISSING | нет заказов/выручки по услуге; оставлены активные/категории/города |
| 10 | 094 | Отдельного референса нет (ref-082 — отчёты) | — | вкладка = ledger-KPI + статусы платежей |
| 11 | 095/096 | Конверсия/удержание; конструктор отчётов и экспорт (ref-144) | blocker | BACKEND_MISSING, UI не создаётся |

### Тесты и проверки (локально)
`flutter analyze` — без замечаний; добавлены `test/amount_format_test.dart`, `test/finance_analytics_fidelity_test.dart` (KPI из списка, даты, отчёты, пустое/ошибка+retry, выплата как страница с Back, a11y selected, 320 dp/200% RU/KK/EN light+dark без overflow). Не проверено: реальный DEV-вид (лид), сравнение side-by-side на устройстве, TalkBack на железе.
## Споры и поддержка 067-075 и раздел Бизнес — per-slot fidelity round 1 (2026-12-22, IMPLEMENTED_UNVERIFIED)
Референсы открыты изображением: ref-181, 019, 161, 176, 127, 177, 030, 190, 039. Сравнение «до» — реальные DEV-снимки телефона (EN, light+dark) `control-sec-disputes*.png`, `control-sec-business*.png`; «после» — только widget-тесты (RU/KK/EN, dark, 160-200 % текста). Side-by-side с DEV-снимком не выполнен: статусы не повышаются, DEV-capture после merge — за лидом.

| Слот | Расхождение (до) | Важность | Решение |
|---|---|---|---|
| 067 список споров (ref-181) | Заголовок «Открытые споры», хотя список показывает все статусы; эталон — «Список споров» | major | исправлено (`dspListTitle`) |
| 067 | На телефоне KPI — горизонтальная лента, видны 1,5 плитки из 4 | major | сетка 2×2 (`KpiGrid`), тест на границы viewport |
| 067 | Чипы «Всего споров (n)» / «Тип спора» — подписи колонок вместо значений «Все» | minor | «Все споры», «Все типы» |
| 067 | KPI «Просрочено», колонки «Клиент», «Срок решения», выбор периода/города/статуса, чекбоксы, «⋮», «Экспорт», «Создать спор», пагинация 1…125 | major/minor | **не реализовано**: нет полей в `GET /control/disputes` (срок решения, клиент скрыт по приватности), спор создаёт клиент, не Control; пагинации нет (честное «Показано: N») |
| 068 карточка спора (ref-019) | Заголовок «Заказ: Z-…» вместо «Спор #id / По заказу … · Создан …»; AppBar «#id» | minor | «Спор #id», подзаголовок «По заказу … · Открыт …» |
| 068 | Блок «Описание сторон» назван «Стороны спора» (дубль заголовка) | minor | `dspPositionsTitle` |
| 068 | Нет блока «Финансовые данные» | major | добавлен `DisputeFinanceCard`: только реальная сумма заказа + честная заметка «комиссия, выплата и удержание не передаются» (нет payment-read) |
| 068 | Кнопка «Запросить дополнительные данные» | minor | добавлена: переводит фокус в поле сообщения треда (реальный канал, без фиктивного флоу) |
| 068 | «Назначить ответственным», «⋮», «Скачать всё», ссылка на заказ, имя/телефон клиента, % комиссии, статус удержания | major | **не реализовано**: BACKEND_MISSING / приватность (см. ниже) |
| 068 (adaptive) | Плитка «Суть спора» переполнялась на 360 dp при шрифте 160 % (RenderFlex 44 px) | major | статус уходит под текст на узком экране/крупном шрифте |
| 069 доказательства (ref-161) | Отдельного экрана с вкладками «Доказательства/Обсуждение/Решение/Аудит», разделение «клиента/исполнителя», комментарии под фото | major | не реализовано: фото в треде не имеют роли автора в контракте галереи; остаётся секция в карточке 068 |
| 070 решение (ref-176) | Три исхода + «сумма компенсации» + «Сохранить черновик» + предупреждение «Важно» | major | оставлены два исхода контракта (`resolved/rejected`), пояснение обязательно, подтверждение/audit без изменений; частичная компенсация, сумма и черновик — BACKEND_MISSING |
| 071 история (ref-127) | KPI возвратов/удержаний/срока, фильтры услуги/периода, колонки «Решил»/«Решение» | major | не реализовано: нет полей; остаются сегменты Решено/Отклонено/Отозван |
| 072 список обращений (ref-177) | Чип «Категория» вместо «Все категории» | minor | исправлено |
| 072 | Вкладки «Просрочены», колонки «Клиент», «Приоритет», «Ответственный», фильтры периода/статуса/приоритета/ответственного, «Создать обращение» | major | не реализовано: нет полей/действий (BACKEND_MISSING) |
| 073 карточка (ref-030) | «Сменить статус», «Назначить», «Создать задачу», быстрые действия, внутренние заметки, вкладка «Внутренний комментарий», канал, приоритет | major | не реализовано (BACKEND_MISSING); экран остаётся с реальным тредом и ответом |
| 074 SLA (ref-190) | Весь экран | blocker | честное отсутствие: заметка `support-sla-note` на списке обращений «приоритет, SLA, ответственный и просрочка пока не ведутся»; отдельного экрана и фейковых графиков нет |
| 075 назначение | Весь экран | blocker | то же: нет assignee в контракте, управляющих элементов нет |
| Бизнес 015 (нет эталона) | На телефоне KPI-лента обрезана (виден 1,5 из 3); бейдж на отдельной строке с пустым местом | major/minor | сетка KPI, бейдж в строке с названием |
| Бизнес 015 | Бейдж «Активная» выводится из `servicesCount>0` — в контракте нет статуса партнёра, ярлык вводил в заблуждение | major | подпись «С услугами / Қызметтері бар / With services» |
| Бизнес 020 (ref-039 — «Сотрудники компании») | Роли, приглашения, статусы сотрудников, «Роли компании» | major | не реализовано: BACKEND_MISSING (в API только специалисты партнёра) |
| 016-019, 021-025 | Эталонов нет | — | вне объёма слотов с картинкой; структура не менялась |

Файлы: `queue_screen.dart` 597→437 (таблица в `queue_parts.dart`), `dispute_screen.dart` 668→423 (карточки в `dispute_cards.dart`), `business_screen.dart` 560→483 (`business_parts.dart`), общий `kpi_tiles.dart`. Back (`section_back.dart`), RBAC, подтверждение/audit решения спора не менялись.
Тесты: `disputes_fidelity_test.dart`, `business_fidelity_test.dart` (+ обновлён `ui_test.dart`).

**BACKEND_MISSING:** срок решения/SLA и признак просрочки споров и обращений; приоритет, ответственный, канал, внутренние заметки обращений; назначение/смена статуса/создание задачи; финансы спора (комиссия, выплата, статус удержания); исход «частичная компенсация» и сумма компенсации, черновик решения; роль автора у фото-доказательств; скачивание доказательств «всё»; список сотрудников компании с ролями/приглашениями; статус партнёра (активна/приостановлена); итоговое количество и пагинация списков споров/обращений; тип документа (видео/PDF) в галерее.
## Control backend: Marketing Center (081/082/085/087), 2026-12-22
Проверка origin/main показала: бэкенд маркетинга уже есть (V45-V62: кампании, промокоды, push-рассылка, атрибуция, эксперименты, сегменты); матрица BACKEND_MISSING устарела для 081/082/085/087. Добавлены только недостающие read-модели (без миграций), все `ROLE_control`, лимит страницы 1..100, фильтры через bound-параметры, `%`/`_` в поиске экранируются:
- `GET /control/marketing/dashboard?from&to` (081): KPI с предыдущим периодом (показы, клики баннеров, маркетинговые заказы, использования промокодов, конверсия), дневной ряд, источники (promo/campaign/other), эффективность баннеров, последние активности. Нет: заказов по баннерам (клики не привязаны к заказам), расходов на рекламу - возвращаются в `unavailable`.
- `GET /control/marketing/promos/page` (085): статус active/scheduled/completed/disabled, счётчики вкладок, поиск, тип скидки, период, пагинация. У промокода в модели нет «названия» и нескольких услуг (только `serviceCode`) - в UI не имитировать. Редактирование не поддержано намеренно (денежные правила неизменяемы: деактивировать и создать новый); «активность» при создании всегда включена.
- `GET /control/marketing/campaigns/page` (082): счётчики по статусам, итоги бюджета/расхода (расход = потраченный бюджет связанных промокодов), просмотры, заказы по связанным промокодам.
- `GET /control/marketing/mailings` (087): push/email/sms-кампании, реальный журнал отправки (`mkt_push_send`), открытия (`push_opened`). Нет: «доставлено» (провайдер сообщает только принятие), email/SMS (провайдер не подключён, `deliverable=false`), вкладка «Шаблоны» (тексты лежат в creative кампании).
- Flutter (только новые файлы): `apps/zangar_control/lib/marketing/marketing_center_api.dart` + `test/marketing_center_api_test.dart`. Подключить лиду: `HttpMarketingCenterApi` к экранам 081/082/085/087; создание промокода/кампании/рассылки уже есть в `POST /promos`, `POST /campaigns`, `POST /campaigns/{id}/push/dispatch`.
Не проверено: сборка и тесты Home Services (Gradle недоступен локально) и Flutter (SDK нет) - ожидается CI.

## Orders 036-048: проход по расхождениям (2026-12-22, ветка claude/control-orders-p2x)

Источники: ref-164 (монитор), ref-101 (карточка/смета), DEV-снимок `design/verification/control/dev-51058475017-control-orders.png`, локальные снимки `docs/control/captures/ctrl-order*.png`. Backend проверен чтением `BookingControllers.java`/`Dtos.java` (не менялся): `GET /control/booking-requests` принимает только `status` и `specialistId`, отдаёт массив без пагинации; поля заказа — номер, услуга, партнёр, специалист, слот, адрес, координаты, цена, `city`, `categoryId`, `paymentIntentId`; данных клиента нет. `GET /control/order-history` пагинируется (offset/limit/q), но это другой вид (история по партнёру/специалисту).

| Слот | Расхождение | Серьёзность | Статус |
|---|---|---|---|
| 036/037 | нет заголовка и подзаголовка на странице | major | исправлено (#837) |
| 036/037 | фильтры Город/Услуга/Статус отсутствуют | major | исправлено: клиентские фильтры по загруженному списку (на сервере нет параметров city/service) |
| 036/037 | нет пагинации и «Показывать по / Всего» | major | исправлено клиентски (10/25/50); серверная пагинация — BACKEND_MISSING; при крупном шрифте футер скрыт и показан весь список |
| 036/037 | нет кнопки обновления | minor | исправлено (кнопка в шапке + pull-to-refresh) |
| 036/037 | колонка «Клиент» | major | BACKEND_MISSING: control-контракт не отдаёт клиента |
| 036/037 | индикатор «Онлайн-мониторинг» | minor | не реализован: realtime нет, имитировать нельзя |
| 036/037 | меню действий «…», чекбоксы строк | minor | не реализованы: нет массовых действий в контракте |
| 036/037 | аватары специалистов | minor | нет фото специалиста в списке заказов |
| 036/037 | дельты KPI | minor | только «Выполнены сегодня» (есть база «вчера»); остальные нужны серверные периоды |
| 036/037 | цвета KPI/дельты захардкожены | minor | исправлено: токены `primary`/`success` |
| 036/037 | compact: сегменты и переключатель «Список/Карта» в двух строках | minor | исправлено: одна строка, переключатель иконками с tooltip |
| 038 | «Проблемные» считаются на клиенте | minor | BACKEND_MISSING (серверного признака нет) |
| 039 | дублирование номера в AppBar и в шапке | minor | исправлено: шапка ведёт с названием услуги |
| 039 | блок «Клиент» (имя/телефон/звонок/чат) | major | BACKEND_MISSING |
| 039 | кнопки «История/Сохранить», фото услуги | minor | не реализованы: нет данных/действий |
| 040 | журнал событий | — | реализован (вкладка «Статусы»); без изменений |
| 041 | правая колонка «Итог по смете», документы/PDF, «Изменить статус» | major/minor | итог есть во вкладке; PDF и правка сметы — BACKEND_MISSING/запрещено state machine |
| 042 | рейтинг и фото исполнителя | minor | нет в контракте |
| 043 | парные галереи до/после | minor | вкладка есть; визуальную сверку не повторял |
| 044 | коммуникации | blocker (backend) | BACKEND_MISSING: честное blocked-состояние сохранено |
| 045/046 | перенос и отмена | blocker (backend) | запрещены state machine для Control; остаются заблокированными |
| 047 | карта | minor | на локальном рендере без тайлов; требуется DEV-проверка |
| 048 | оплата | minor | суммы только серверные; без повторной визуальной сверки |

Проверки: `flutter analyze` чисто; `flutter test apps/zangar_control` проходит (новые тесты: orders_filters_test, order_detail_header_test, orders_header_test; крупный шрифт 200 % на 320 dp, тёмная тема, RU/KK/EN). Не проверено: DEV-снимки после правок (нужен dev-app-login-capture role=control), TalkBack/VoiceOver на устройстве, визуальная сверка вкладок 041-043/048 на этом проходе, тёмная тема вкладок детали.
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


## Backend identity/RBAC 2026-12-23 (B3, B11, B12 решены; B4 DEV применён)
- ADR-016 (операторские роли, администраторы, audit log) и ADR-017 (справочник клиентов, блокировка). Миграции V63 (`control_operator`, `control_audit_log`), V64 (`control_client_block`). Эндпоинты и Flutter-клиенты перечислены в BLOCKERS B11/B12.
- Экраны 010–014 и 102–108 по-прежнему не повышены: нужны UI (лид подключает `AdminApi`/`ClientDirectoryApi`), DEV-деплой миграций и DEV-проверка с реальным снимком. Для 106/108 показывать честное отсутствие данных.
- Лиду подключить: `GET /control/me` при старте (скрывать разделы по `permissions`); 102 список → `AdminApi.list`; 103 → `invite`; 104/105 → `changeRole`/`deactivate`/`activate`; 107 → `auditLog`; 010 → `ClientDirectoryApi.overview`; 011 → `orders`; 012 → `addresses` (403 → «нет прав»); 013 → `reviews`/`disputes`; 014 → `block`/`unblock`/`blocked`. Обработать коды 403, 404 `client_not_found`/`operator_not_found`, 409 `self_change_forbidden`/`last_super_admin`/`operator_exists`/`bootstrap_subject`/`operator_subject`, 422.
- Старые Control-эндпоинты пока требуют только роль `control`; перевод на `@operators.can(...)` — поэтапный follow-up.

## Control backend: Analytics 095/096 and Settings 112/115/117 (backend workstream)

Backend (Home Services, migration V67, no existing table changed). Evidence is CI only; no DEV screenshots yet.

- 095 `GET /api/v1/control/analytics/retention`: funnel, conversion/retention30/repeat/churn in basis points, daily series, six monthly cohorts (day 0/7/14/30/60/90, null while immature), definitions.
- 096 `GET .../analytics/reports/preview` and `.../reports/export` (server CSV, UTF-8 BOM, formula-injection neutralised, 10,000 row cap with `X-Report-Truncated`, audited); `GET|POST .../reports/templates`, `DELETE .../templates/{id}` (max 50, unique name). Only `csv` exists: xlsx/pdf return 422 `unsupported_format` (honest absence).
- Permission: ANALYTICS_READ (analyst, super_admin) through the operators RBAC.
- 112 `GET /api/v1/control/settings/notifications`: channels by real wiring (push connected only when the FCM sender is enabled; sms/email are `not_configured`), the real push template catalog (read-only, texts stay in code), outbox delivery counts. No editable templates and no SMS/email toggles exist, so none are offered.
- 115 `GET .../settings/integrations`: maps, payments, push, photo storage, identity, sms (external), email, api/webhooks (not_available). Never returns URLs or secrets.
- 117 `GET .../settings/maintenance`, `PUT .../maintenance/mode`, `PUT|DELETE .../maintenance/window`, `POST .../maintenance/integrity-check`. While in force, `/api/v1/**` except `/api/v1/control/**` and `/api/v1/payments/webhooks/**` answers 503 `maintenance` with Retry-After (5 s cache, fails open). Changes need ADMINS_MANAGE and are audited. Backups, versions and cache clearing are not available and must be shown as such.

Lead must wire (new files only so far): `lib/analytics/analytics_reports_api.dart` (`HttpAnalyticsReportsApi`) and `lib/settings/platform_settings_api.dart` (`HttpPlatformSettingsApi`) into screens 095, 096, 112, 115, 117; the CSV bytes go to the platform file-save mechanism.

## Control backend: order actions 044/045/046 (backend workstream)

ADR-018 (`architecture/adr/018-control-order-actions.md`), migration V68. Evidence is CI only.

- 046 `POST /api/v1/control/booking-requests/{id}/cancel` (category + reason + `Idempotency-Key`), 045 `POST .../reschedule` (slot + reason + key): both use the existing order state machine with actor role `control`, so the client, business and specialist are notified by the existing order-event trigger. Audited in `control_configuration_event` (reason in the idempotency ledger); permission DISPUTES_RESOLVE (support, super_admin). 409 `invalid_state` outside allowed states, 409 `idempotency_conflict` for a reused key with another payload.
- 044 `GET .../communications` (ORDERS_READ): order history, dispute and support threads, call requests, operator actions and internal notes, newest first, capped at 200. `POST .../notes` adds a control-only internal note. The client–specialist chat (ADR-022) is opened on request with CHAT_REVIEW inside a dispute or support case and every read is audited; sending a message to a party still goes through the dispute or support thread.
- Cancel does not refund (same as the existing cancel path); the settings integrity check lists paid-but-cancelled orders without a refund.

Lead must wire: `lib/order_actions/order_actions_api.dart` (`HttpOrderActionsApi`) into screens 044, 045, 046; generate one idempotency key per submit attempt and reuse it on retry.
## DEV evidence, capture run 51279548752 (APK run 51240098945, main ec58aa4), 2026-12-23

Phone captures of the compact layouts merged after the 2026-12-22 sweep (before: run 51146514533). Files: `design/verification/control/dev-51279548752-sec-{catalog,business,specialists-dark,finance-dark}.png`; the other 20 images of the run (12 sections light + dark) were reviewed but are not stored.

Observed (real DEV data, no skeleton frames after the capture wait fix #847):
- Single title (AppBar only) on all four; subtitles wrap to two lines instead of truncating.
- Specialists: three equal KPI tiles in one row; "Unverified" counter visible (was off-screen).
- Finance: tabs no longer clipped ("Reconciliation & rates" readable); KPI wraps to a second row instead of clipping.
- Catalog: services list renders with real data; category chips scroll horizontally.
- Business: KPI strip still scrolls sideways (second tile partly cut) - minor, open.
- Catalog: "Reset" sits alone on its own row between filter rows - minor, open.

Not done: side-by-side comparison against the owner reference per slot (needs reference images open next to each capture), wide layout, a11y on device. No status raised from this evidence.
## UI Администраторы 102–108 и карточка клиента 010–014 (2026-12-23, локально, без DEV-проверки)
Подключено к API из PR #840/#846: `GET /control/me` при входе (`ControlAccess`), `AdminApi`, `ClientDirectoryApi`. Статусы в матрице не меняются: нет DEV-деплоя и DEV-снимка.

**Референсы (по SCREEN_MASTER_PLAN):** 102 ref-129, 107 ref-186, 009 ref-130; для 010–014 PNG нет (B9). Ref-129 (список): хлебные крошки, заголовок+подзаголовок, «Экспорт», «Добавить администратора», поиск, фильтры «Роль/Статус», таблица (чекбокс, аватар+имя+e-mail, роль-пилюля с иконкой, статус-точка, «Последняя активность», карандаш и «⋯»), «Показано 1–8 из 24», «10 на странице», номера страниц. Ref-186 (аудит): 4 KPI-плитки, фильтры (период, пользователь, действие, ресурс, поиск), «Сбросить/Экспорт», таблица (дата, пользователь, действие-бейдж, ресурс, описание, «⋯»), пагинация.

**Таблица расхождений (раунд 1 → раунд 2, снимки `docs/control/captures/ctrl-{admins-list-wide,admins-list-phone,admins-audit-wide,admins-sessions-wide,client-card-wide,client-card-phone,client-blocked-wide,clients-list-blocked-wide}-local.png`, test harness `test/admin_clients_shots_test.dart`):**
| Экран | Расхождение | Серьёзность | Решение |
|---|---|---|---|
| 102 | e-mail/телефон, «Последняя активность», аватары-фото, чекбоксы/массовые действия, «Экспорт» | major | API не отдаёт (в операторе только sub, имя, роль, статус, даты): честное отсутствие, вместо e-mail показан sub, вместо активности «Добавлен»; без мёртвых контролов |
| 102 | статус «Заблокирован» (красный) | minor | в модели только active/inactive |
| 102 | поле поиска обрезало подсказку | minor | исправлено в раунде 2 (340 dp) |
| 102 | карандаш «Изменить» | minor | объединён с «⋯»: «Изменить роль», «Деактивировать/Активировать» |
| 104/105 | профиль администратора и матрица ролей отдельными экранами | major | нет эндпоинтов профиля/матрицы: действия доступны из списка (роль, активация); матрица не показывается, чтобы не дублировать серверные права в клиенте |
| 106/108 | сессии, события безопасности | blocker | данные в Keycloak, ADR-016 п.7: вкладки с текстом «Недоступно из этого сервиса», без выдуманных данных |
| 107 | KPI-плитки, фильтр «Ресурс» и поиск по описанию, «Экспорт» | major | API: фильтры actor/action/targetType/targetId/from/to, нет агрегатов и экспорта; реализованы доступные фильтры + пагинация |
| 107 | в таблице «Описание» | minor | вместо описания: действие, объект (тип: id), причина |
| 010–014 | нет референсов | — | собственная композиция на токенах дизайн-системы: шапка (аватар, имя, бейдж «Заблокирован», кнопка), вкладки Обзор/Заказы/Адреса/Отзывы/Споры; телефон и e-mail не показываются (ADR-017) |
| 010 | плитки разной высоты | minor | исправлено в раунде 2 (одинаковая высота) |
| 009 | телефон, дата регистрации, город, действия-глаз/карандаш | major | прежнее ограничение контракта списка; добавлены тап по строке/карточке (открывает карточку) и бейдж «Заблокирован» |

**Права и навигация.** Раздел «Администраторы» виден только при `ADMINS_MANAGE` или `AUDIT_READ`; вкладка «Операторы»/кнопка «Добавить» — `ADMINS_MANAGE`, «Журнал аудита» — `AUDIT_READ`; карточка клиента открывается при `CLIENTS_READ`, «Адреса» — `CLIENTS_ADDRESSES_READ` (при 403 всё равно «Нет прав на просмотр адресов»), блокировка — `CLIENTS_BLOCK`. Не загрузился `me()` — защищённые элементы скрыты. Без объекта доступа (сборка без API) раздел «Администраторы» остаётся прежней заглушкой. Back: стрелка и системная «Назад» из карточки/формы возвращают в список секции (`maybePop`), форма приглашения под `UnsavedChangesGuard`.

**Не проверено:** DEV (деплой миграций V63/V64 и образа с эндпоинтами, DEV-снимок через `dev-app-login-capture.yml`), реальные данные, тёмная тема/KK на снимках (покрыты widget-тестами без оверфлоу, снимки только RU light + проверочные тёмный/KK локально). Ошибки: 403/404/409 (`operator_exists`, `self_change_forbidden`, `last_super_admin`, `bootstrap_subject`, `operator_subject`)/400-422 → сообщения RU/KK/EN (`lib/ui/localization/admin_{ru,kk,en}.dart`, `admin_errors.dart`).

**Структура кода:** `lib/admin/access.dart` (права), `lib/clients/client_link.dart` (бейдж блокировки), `lib/ui/admins/*`, `lib/ui/client_card/*`, `lib/ui/paged_view.dart`; `control_shell.dart` 803 → 799 строк, `clients_screen.dart` 774 → 748 (KPI-плитка вынесена в `clients_kpi.dart`). Тесты: `admin_errors_test`, `admins_gating_test`, `admins_flow_test`, `client_card_test`.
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

## Control backend gaps: finance, disputes, promo edit (2026-12-23)

Backend audit against the real controllers (the matrix text predates #846-#855). Already present and NOT re-done: marketing dashboard/campaigns/promos page/mailings (081, 082, 085, 087), notification settings (112, template catalog is code, read-only), integrations/maintenance (115, 117), analytics 095/096. Evidence is CI only; statuses unchanged. OpenAPI 1.95.0 (428 operations), migration V75, permission FINANCE_WRITE (super_admin, finance; ADR-016 table).

| Slots | Endpoints | Permission | Flutter client (new file, not wired) |
|---|---|---|---|
| 061, 062 | `GET /control/finance/payments` (filters status/provider/partnerId/q/period, totals over all matching rows), `GET .../payments/{id}` (order context, settlement legs, event timeline, refunds, `clientSubject` for the client card) | FINANCE_READ | `lib/finance/finance_api.dart` |
| 063 | `POST .../payments/{id}/refund` (Idempotency-Key UUID and reason mandatory; replay moves no money twice; same key + other amount 409; audited `finance.refund`), `GET .../refunds` | FINANCE_WRITE / FINANCE_READ | same |
| 064, 065 | `GET .../payouts` (per-company accrual for a period, paged), `GET .../payouts/{partnerId}` (paged ledger legs) | FINANCE_READ | same |
| 066 | `GET .../export?kind=payments\|refunds\|payouts` CSV (20000 rows cap, `X-Report-Truncated`, formula-safe, audited `finance.export`) | FINANCE_READ | same |
| 067, 071 | `GET /control/dispute-cases` (paged queue and history: status, reason, company, period, text, sort; counts per status; age, message and photo counts) | ORDERS_READ | `lib/disputes/dispute_cases_api.dart` |
| 068, 069 | `GET /control/dispute-cases/{id}` (order and payment context, `clientSubject`, evidence list, repeat counts; open photos via the existing `/control/disputes/{id}/photos/{photoId}/view`) | ORDERS_READ | same |
| 070 | `POST /control/dispute-cases/{id}/decision` (outcome, resolution >= 5 chars, optional `refundTenge`; refund and decision in ONE transaction, refund checked before the dispute is touched; Idempotency-Key UUID mandatory, ledger `control_dispute_decision` V75; audited `dispute.resolved\|rejected`) | DISPUTES_RESOLVE | same |
| 085, 086 | `GET/PUT /control/marketing/promos/{id}`, `POST .../activate` (code, funding, company, personal target, campaign immutable; discount definition frozen after the first redemption, 409 `promo_locked`; limit/budget not below usage) | role control (as the other marketing endpoints) | `lib/marketing/promo_edit_api.dart` |

Blocker found (not changed, owner decision): `ops/runtime-grants.sql` and the gate `ops/check-runtime-grants.sql` (#821) deliberately keep `home_banner` read-only for the runtime role (only `image_key` is updatable), yet the existing `POST/PUT /control/banners` write other columns, so banner create/edit is denied under the least-privilege role. Banner write (083, 084) therefore cannot work on DEV until the owner relaxes that gate (e.g. `GRANT SELECT, INSERT, UPDATE ON home_banner` plus the matching assertion); a banner reorder endpoint was NOT added for the same reason.

Honest absences (no data, nothing invented): payouts are ledger accruals, the service stores no paid-out/transfer state and no bank statement; no client-specialist chat (disputes/support threads only, see 044); no SMS/e-mail delivery metrics or templates (push catalog only, 112); no backups; refund for a payment made through a real PSP is bounded by the provider adapter (only the mock provider is wired); dispute assignee/priority does not exist (support has it, disputes do not; needs a product decision); no refund reason on refunds made before this change (`reason` null). Legacy `GET /control/disputes`, `POST /control/disputes/{id}/resolve` and `POST /control/payments/{id}/refund` stay for compatibility; new screens should use the endpoints above.

## Wiring of merged backends: specialists 027/028/032, reviews 079/080, orders 036-038 (local, no DEV capture)

Wired by `ControlBackends` (`lib/shell/control_backends.dart`, provided in `app.dart`, built in `main.dart`): the shell constructor is untouched. Status in the matrix is NOT raised: there is no DEV deploy of these endpoints and no real DEV screenshot yet. Local evidence is widget/API tests with the Ahem font only (`test/wiring_api_test.dart`, `test/wiring_screens_test.dart`), no golden or screenshot paths.

**References opened and inventoried:** ref-164 (orders), ref-121 (requests), ref-025 (profile), ref-172 (specialist services), ref-157 (complaints), ref-124 (rating analytics). Round 1 = inventory against the previous implementation (client-side list, no requests/complaints/analytics screens); round 2 = widget tests of the wired composition. No before/after image pair was captured; that stays for the DEV capture workflow.

| Slot | Reference element | Result | Severity if kept |
|---|---|---|---|
| 036-038 | KPI strip (5 tiles) | two tiles from the server (total / problems); "in work", "scheduled", "done today" need multi-status or date aggregates the list endpoint lacks | major |
| 036-038 | tabs All / In work / Scheduled / Completed / Problems with counts | All, Completed, Problems; Problems count is the server `problems`; `status` accepts one value, so "In work"/"Scheduled" are reachable through the status dropdown only | major |
| 036-038 | search + city + service + status filters | all four are server parameters; city/service lists come from the catalog, plus a period filter (from/to) | - |
| 036-038 | Client column, problem marker | added (name, honest "no name"; the opaque subject is never shown); marker with reason tooltip (dispute / overdue) and row tint | - |
| 036-038 | page numbers 1..N | prev/next + size 10/25/50 with server `total` | minor |
| 036-038 | row actions menu, checkboxes, export | not drawn (no action in this slice, 044-046 belong to another agent) | minor |
| 036-038 | price | row carries `priceFrom` only (no price type), shown as amount | minor |
| 027 | tabs with counts, search, approve / reject (+reason), take into review | wired to `/control/specialist-requests`; photo, specialization/city/status dropdowns, export, "invite specialist", bulk checkboxes absent (not in the contract) | major |
| 028 | hero counters, details, documents, edit, deactivate | `SpecialistProfileExtra` on `GET/PUT .../profile`, `PUT .../active` (409 `has_open_jobs` explained); photo, e-mail, skills chips, "average response" and block-with-reason absent; documents list is empty on DEV (intake lives in the Pro app) and says so | major |
| 032 | table, filters, sort, link/unlink | wired to `/control/specialist-services` (search, status, sort, direction); photo, specialist/category pickers, "add service", copy, "on moderation" status absent | major |
| 079 | tabs with counts, reason/priority/period/search filters, decision | wired; "complainant" is the complaining company (no consumer identity); export and bulk absent | minor |
| 080 | KPI, distribution, timeline, top specialists, categories | wired incl. categories and period; city/category pickers and the order-result donut absent (only `withDispute` exists) | major |
| review list | period filter, publication reason, reply thread | `from/to` filter, optional reason dialog, replies section (`/control/reviews/{id}/replies`); `offerId`/`specialistId` supported by the client and by `ReviewsQueueView` constructor, no picker yet | minor |

**Permissions:** these endpoints are guarded by `ROLE_control` only (no `@operators.can`), so there are no `Perm` codes to add to `ControlAccess`; a 403 renders the localized "no permission" state, and no control is drawn without data. **Back:** the profile edit form uses `pushFormPage` (unsaved-changes guard); lists keep filters when returning from an order. **Known gaps:** the order row has no payment intent / specialist id / map point, so opening an order resolves the full DTO from the legacy list (fallback: row data); the map view reads the legacy list for the current page only.
### 095 / 096 подключены к API (2026-12-23)
`AnalyticsScreen(reports:, access:)`: вкладки «Конверсия и удержание» (retention: воронка, ставки в б.п. с прошлым периодом в скобках, ряд по дням, когорты; null = «—») и «Отчёты» (preview с дельтой к прошлому периоду — при нуле базы процент не выдумывается, серия, серверный CSV, шаблоны сохранить/применить/удалить) показываются только при `reports != null` и праве `ANALYTICS_READ` (`Perm.analyticsRead`). CSV: web — скачивание файла, приложение — копирование (платформенного file-saver в проекте нет; сообщается явно), `X-Report-Truncated` показывается. Не реализованы фильтры city/category/partner/status в UI (API их поддерживает). **Требуется от lead:** передать `reports: HttpAnalyticsReportsApi(...)` и `access:` в `AnalyticsScreen` из `control_shell.dart`/`app.dart` (мне запрещено править shell) — до этого вкладки не видны. Settings 112/115/117 не сделаны (нет раздела/маршрута в shell).
## Wiring batch: catalog editor 054/055/060, geography 099-101, marketing center 081/082/085/087 (2026-12-23)

Scope: connect already merged backend clients (`catalog/service_editor_api.dart`, `geo/geo_api.dart`, `marketing/marketing_center_api.dart`) to the Control screens. Statuses in the matrix are NOT raised: there is no DEV capture yet, local renders use the Ahem test font, so the result is wired + unit/widget-tested only (not VISUAL_VERIFIED, not DEV_VERIFIED). No before/after screenshots are attached for the same reason; the "after" proof is the DEV capture to run after merge.

References opened and inventoried (design/home-services/control/candidates): ref-117 (054, first variant) and ref-175 (055), ref-007 (099), ref-149 (100), ref-091 (101), ref-180 (081), ref-137 (082), ref-193 (085), ref-171 (087).

### 054/055/060 service editor (ref-117, ref-175)
| Element in reference | Implementation | Severity if different |
|---|---|---|
| Back arrow + title, two columns (main info / images + extras), Save + Cancel footer | same composition (`ServiceEditorScreen`, wide >= 900 two columns, compact stacked, `se-save`/`se-cancel`) | - |
| Name, category, description with counter /500, price with ₸, duration | name (120), category and city dropdowns, description (500, counter), price in ₸, price type, duration in minutes (15-480), warranty | minor: duration is a number field, not a "2 h 30 min" dropdown |
| Subcategory select | not shown: categories are a flat list in the contract | minor, recorded |
| Image gallery with upload/delete | honest absence: note + server counts (images, specialists); photos are uploaded by the company | major, recorded (no Control image contract) |
| Toggles active / showcase / popular; checkboxes online payment, visit | active, featured ("show in recommendations"), online payment, requires visit map 1:1 to the draft | minor: "popular" has no separate field |
| Publication region select, "Delete service" | not shown; note explains hiding via "Active service" | major, recorded (no delete/region API) |
| Attributes (060) | editable list, <= 30, code `[a-z][a-z0-9_]{1,39}` unique, value <= 200, saved by `PUT .../attributes` | - |
Partner is required on create (picker from `GET /control/partners`), fixed on edit. Create uses a client-generated id (retry-safe); if attributes fail after the service was stored, a retry only repeats the attributes. Errors: `invalid_city`, `invalid_category`, `partner_not_found`, `schedule_locked` have explicit RU/KK/EN texts. Back with unsaved input asks first (`UnsavedChangesGuard(isDirty)`).

### 099/100/101 geography (ref-007, ref-149, ref-091)
| Element in reference | Implementation | Severity |
|---|---|---|
| Zones tab: search, All/Active/Inactive with counts, list with colour, city, status, pager | server-paged list (`GET /control/geo/zones`), counts from the server | - |
| Base map with polygons, legend | schematic outline drawing (CustomPaint) without a base map; note on screen (no map service for Control, B5) | major, recorded |
| Zone editor: name, city, colour, included districts (+ partial), categories (all / selected), status | all present; colour is a hex field with 6 presets | minor |
| Polygon drawing tools on the map | outline typed as `lat, lon` lines (3-200 points) with live schematic preview; area computed by the server only | major, recorded |
| Coverage: KPIs, district table with % bar, services, specialists, orders, period, map | KPIs and rows from `GET /control/geo/coverage` (city, 7/30/90 days, search, covered filter, pager); no "+2.8 p.p." delta (server gives none), no map, no export, no "by services" tab | major, recorded |
Writes are hidden without `CATALOG_WRITE` (ControlAccess); the server currently checks only the base `control` role there.

### 081/082/085/087 marketing (ref-180, ref-137, ref-193, ref-171)
| Element in reference | Implementation | Severity |
|---|---|---|
| Dashboard KPIs with deltas, orders chart, sources, banner table, activities | all from `/marketing/dashboard`; delta computed only when the server returns a previous value; chart is a bar series of one metric | minor |
| Banner orders/conversion, expenses | listed under "Not available" with the server's own reason | recorded |
| Campaigns table with create/edit, period filter | list with budget/spend/views/orders and server counts; no create/edit, no period filter | major, recorded |
| Promo name, create/edit/duplicate | code-only rows (server stores no name); note on screen; no create/edit | major, recorded |
| Mailings: delivered, templates/audiences/statistics tabs, email/SMS metrics, create form | sent/failed/no-device/opened and open rate only for push; email/SMS rows say "no metrics"; no templates tab, no create | major, recorded |
Tabs: Dashboard, Banners (existing 083/084), Promo codes, Campaigns, Mailings.

### Checks (local)
`flutter analyze` clean; new tests: `service_editor_wired_test.dart`, `geo_wired_test.dart`, `marketing_center_wired_test.dart` (Loading/Empty/Error+Retry, validation, error codes, read-only, Back guard, 360 dp). Not run: DEV capture, dark theme/KK/EN renders, CI.
### Round 2: wiring to the new backends (2026-12-23, IMPLEMENTED_UNVERIFIED)
- **074/075 Support:** `SupportQueueScreen` uses `SupportSlaApi` (derived from `HttpSupportApi`, or a `SupportSlaProvider` fake): server filters (status, overdue, unassigned, mine, priority, search), «Показать ещё» pagination, SLA stats (open/overdue/avg first response/within SLA, by priority), priority badge, time left/overdue, assignee. Card of a request: `SupportTriageCard` (priority, assign to me / unassign). The old "not tracked" note remains only when no SLA backend exists.
- **044-046 Order card:** `OrderActionsBar` (reschedule/cancel only for allowed statuses, with DISPUTES_RESOLVE), `OrderActionDialog` (reason 5-300, cancel category, slot picker, one Idempotency-Key per payload, reused on retry), `OrderCommunicationsTab` (feed, internal notes, honest «no client-specialist chat»; ORDERS_READ to read, DISPUTES_RESOLVE to write). Errors mapped: 403, invalid_state, slot_taken, invalid_reason.
- **067-073 Disputes:** resolve / request data / message composer hidden without DISPUTES_RESOLVE (server remains the authority).
- Permissions reach pushed screens via `AccessScope` (new `admin/access_scope.dart`, installed in `app.dart`) — `control_shell.dart` untouched.
- Not done: operator picker for assignment (only me/unassign), dispute 069/070/071 composition beyond round 1, no DEV verification or side-by-side.

## Settings 112/115/117, Reviews, Analytics, Dashboard/Events/Profile/Auth comparison (2026-12-23)

Matrix not raised. Before: DEV captures of the section pages only (reviews, analytics overview, settings top); no DEV capture exists for any other screen below. After: local renders with real fonts and fake data for the three new screens (`docs/control/captures/ctrl-ps-112-notifications.png`, `ctrl-ps-115-integrations.png`, `ctrl-ps-117-maintenance.png`; round 2 fixed a truncated title and field label, round 1 found an unbounded-button layout crash under the app theme). DEV verification after deploy is still due.

Fixed: review dates shown as ISO (now `dd.MM.yyyy HH:mm` local); Analytics GMV/after-refunds showed 0 with 2 succeeded payments (`/control/payments/totals` sums only intents that have a `partner_payable` ledger leg; why those two have none is not verified). When the loaded payments exceed the ledger total, Analytics now shows the list sum under a "from payment list" label with a note; Finance > Reports still shows the ledger figure.

| Slot (ref) | Discrepancy | Severity | Status / reason |
|---|---|---|---|
| 112 (ref-169, ref-108) | channel toggles, "configure", sender/quiet hours/limits, template create/edit, scenarios and send history | major | absent: read-only API, no SMS/e-mail/WhatsApp provider |
| 112 | table with names, status, updated date | minor | cards with event, code, app, category, languages |
| 115 (ref-173) | add/configure, tabs, analytics integration | major | absent: no write API; server statuses only |
| 115 | server notes are English only | minor | shown as sent |
| 117 (ref-080) | platform version, updates, backups, cache/reindex/recount actions, tabs | major | absent: no contract |
| 117 | mode switch, planned window, integrity check, journal | - | implemented; writes need `ADMINS_MANAGE`, unsaved-changes guard |
| 109 (ref-192) | platform name/URL/timezone, session lifetime, MFA, regional formats | major | absent; page keeps interface, session, help, cities, status, security |
| 110, 111, 113 (ref-170, ref-029, ref-092) | order/payment settings and feature flags | blocker | no settings write contract |
| 114, 116 (ref-133, ref-139) | full dictionaries; all-services monitoring | major | cities only; this service only |
| 076/077 (ref-090, ref-120) | client name, service/company filters, export, bulk, hide/reject statuses, numbered pages | major | not in contract |
| 076/077 | period picker is an icon; summary is one card instead of five on phones | minor | kept |
| 078 (ref-125) | photos, client identity, edit/delete | major | not in contract; replies and history exist |
| 079 (ref-157) | complaint number, client complainant, export, bulk | minor | complainant is the company |
| 080 (ref-124) | city/category pickers, order-result donut, deltas | major | not in contract |
| 088/089 (ref-128, ref-163) | period and city filters, deltas, map, export | major | overview uses newest 200 orders / 500 payments |
| 090-093 (ref-134, ref-085, ref-006, ref-178) | dynamics, activity, load, revenue per company/specialist/category, export | major | counts and tops from loaded samples |
| 094 (ref-082) | period table, structure donut, export | major | ledger totals and statuses only; see GMV note |
| 095/096 (ref-067, ref-144) | city/category/partner/status filters, XLSX/PDF, ready reports, schedule | major | retention and CSV reports wired; not visible in the DEV capture (tabs off-screen), unverified |
| 006/008 (ref-060, ref-068) | map of live orders, courier-type KPIs | minor | reference is a delivery product; no DEV capture of Home, unverified |
| 007 (ref-148, ref-068) | search, type filter, detail pane, "important now", donut, mark read | major | feed, severity counts, tabs, period, paging exist; unverified on DEV |
| Profile (no own reference; ref-192 session block) | admin name/role in header and session card | minor | generic "operator account"; not changed |
| 001 (ref-034) | e-mail/password form in app | - | deviation by design: Keycloak hosts sign-in; illustration differs, not captured |
| 002-004 (ref-043, ref-040, ref-003) | code, MFA enrolment, recovery screens | - | Keycloak pages; not app screens |
| 005 (ref-055) | "contact administrator" link | minor | home/settings exits instead; no contact contract |

## Catalog, geography, marketing against DEV captures (2026-12-23, promo card/create/edit wiring)

References: ref-106 (053), ref-182 (098), ref-180 (081), ref-193 (085), ref-010 (086), ref-166 (083). "Before": DEV phone captures of the three section roots. "After": local renders with real fonts and fake data (`test/promo_shots_test.dart`, two rounds); **no DEV capture yet**, so no status is raised. Tabs other than the section root (zones, coverage, banners, campaigns, mailings, editors) have no DEV capture.

| Slot | Discrepancy | Severity | Result |
|---|---|---|---|
| 085/086 | no promo card, create, edit or re-activation; rows not tappable | blocker | fixed: card, create, edit, deactivate, activate over the existing contract |
| 085 | discount type filter missing | significant | fixed (server `kind`) |
| 085 | name column, several services, duplicate, bulk select, period filter | significant | not done: no name or service list in the contract; the other three are not built |
| 086 | form left, preview right | significant | fixed on wide, stacked on a phone |
| 081 | header subtitle described banners on every tab | significant | fixed per tab |
| 081 | KPI delta truncated; banner metrics row overflowed at phone width; empty chart area when all zero | significant | fixed |
| 081 | area chart by source, donut, period picker | significant | not done: the daily series is not split by source; bars and a list stay |
| 053 | city code instead of city name | minor | fixed |
| 053 | disabled Reset alone on its row | minor | fixed (shown only with active filters; ref-106 shows it always) |
| 053 | publish badge wrapped mid-word (ru, phone) | significant | fixed |
| 053 | publish switch offered without CATALOG_WRITE | significant | hidden without the permission (server gating merged in #887) |
| 053 | images, last-update date, bulk select, import/export, delete, duplicate, subcategory/package tabs | major | not available in the contract (list has creation date only) |
| 097 | city row showed a latitude range as coordinates | significant | fixed: city centre |
| 097 | third KPI tile alone on its row (phone) | minor | kept |
| 098 | country, time zone, area, photo, per-service availability, operating settings, last-change author | major | not in the contract |

## Finance 061-066 и Disputes 067-073: подключение бэкенда PR #871 (2026-12-23, IMPLEMENTED_UNVERIFIED)

Finance и споры читают `/control/finance` и `/control/dispute-cases`: серверные фильтры и страницы, карточка платежа,
возврат (`FINANCE_WRITE`, причина, один `Idempotency-Key` на повтор без ответа), решение по спору (`DISPUTES_RESOLVE`,
возврат необязателен). Локальные снимки на фейках (не DEV): `design/verification/control/*-ops-after-local-{phone,desktop}-ru.png`.
Боковое меню и верхняя панель референсов на снимках отдельного экрана отсутствуют (их рисует shell).

| Слот (референс) | Расхождение | Серьёзность | Итог |
|---|---|---|---|
| 061 (096) | Вкладки по типам операций, строки комиссий и выплат в общей ленте | major | нет единой ленты транзакций в API: вкладки «Платежи / Возвраты / Выплаты / Отчёты» |
| 061 | Проценты динамики в KPI, «Поступления/Списания», XLSX, выбор «строк на странице» | major | не реализовано: нет данных; экспорт только CSV, страница 20 |
| 061 | Поиск и период в одной строке, кнопка «Фильтры» | minor | поиск, чипы статусов и «Период» друг под другом |
| 062 (031) | Имя и телефон клиента, телефон компании, фото услуги, «Открыть заказ», метод оплаты, IP и источник, чек PDF | major | не реализовано: нет полей/эндпоинтов; клиент не раскрывается |
| 062 | Порядок блоков: итог + заказ/участники, история + дополнительно с возвратом | minor | исправлено в раунде 2 |
| 063 (тайл 167 `audit/contact160.jpg`, не ref-029) | KPI «в обработке/отклонено», фильтры статуса, причины и метода, «Создать возврат» | major | у возврата нет статуса и метода; возврат оформляется из карточки платежа |
| 064 (018) | Статус выплаты, реквизиты, «Выплатить» | blocker | переводов нет: показаны начисления по реестру, это сказано на экране |
| 065 (033) | История статусов выплаты, банковские данные | blocker | то же: карточка начислений со строками реестра |
| 066 (082) | График, donut, дневная таблица в окне экспорта | major | экспорт платежи/возвраты/начисления (CSV); отчётная вкладка без изменений |
| 067 (181) | «Просрочено», «Срок решения», клиент, город, «Экспорт», «Создать спор», чекбоксы | major | нет полей/действий; добавлены страницы, период, порядок |
| 067 | Колонка «Сумма» | minor | скрыта: строка очереди не отдаёт сумму |
| 068/069 (019, 161) | Комиссия, выплата, статус удержания; видео, PDF, «Скачать всё» | major | оплата/возвращено/доступно из платежа; только фото, по авторам |
| 068 | «Назначить ответственным», «Закрыть без решения», телефоны сторон | major | нет в контракте |
| 068 | Финансы и позиции сторон в две колонки | minor | остаются друг под другом |
| 070 (176) | Третий исход «частично», черновик | major | два исхода контракта; частичный возврат задаётся суммой |
| 071 (127) | KPI истории, фильтр «кто решил» | major | история: фильтр статуса и период; автор решения только в карточке |
| 072 (177) | Фильтр категории, клиент, «Создать обращение» | major | не реализовано: очередь SLA без `category`, клиент не раскрывается |
| 073 (030) | Смена статуса, задача, внутренние заметки, вложения в ответе | major | без изменений: есть приоритет, назначение, тред и ответ |

Не проверено: DEV-снимки и реальные ответы `/control/finance` и `/control/dispute-cases` после этого изменения, тёмная тема
новых экранов, скачивание CSV в браузере (в тестах проверен путь через буфер обмена).

## DEV verification of 112/115/117, Reviews, Analytics (2026-12-24)

DEV app login capture runs 51513647900 (sections and the three platform screens, APK run 51510939982) and 51512826129 (dashboard, event center, orders).

| Slot | Result on DEV | Severity |
|---|---|---|
| 112 | Loads: channel statuses, push counters, 64 templates (light and dark) | ok |
| 115 | Loads: status counters and integration cards from server configuration | ok |
| 117 | Fails to load: `permission denied for table platform_maintenance` (Home Services log) | blocker |
| Reviews | Dates shown as dd.MM.yyyy HH:mm | ok |
| Analytics overview | GMV shown as "from payment list", 5 000 ₸ | ok |

Cause of 117: `ops/runtime-grants.sql` had no grant for `platform_maintenance`, `analytics_report_template`, `control_configuration_event`, `review_moderation_event`, `control_order_action` and `booking_control_note`. Grants and a guard test are added in this change. They reach DEV only after the manual `Home Services DB` workflow (mode `migrate`); 117 is not verified until it has run.
