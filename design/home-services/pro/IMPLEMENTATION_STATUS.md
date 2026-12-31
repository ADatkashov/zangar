# ZANGAR Pro — Implementation Status (Home Services MVP, 88 макетов)

Дата аудита: 2026-12-12. База: main `baddaf6`. Референсы: `design/home-services/pro` —
95 WhatsApp-файлов (порядок получения не равен плану) + 5 легаси PNG (`PRO-001..005`,
ранний набор requests/services, superseded новым сетом).

Обновление 2026-12-15 (visual waves 1-3, PR #409/#414/#419): карточки заказов refs 16-19 — строка
маскированного имени клиента (B2) во всех вариантах; смета ref 38 — карточка заказа, подписи
«Название сметы»/«Описание (необязательно)» со счётчиком 0/300, сводка «Итого к оплате»;
баннеры статусов смет refs 43/44/45 в JobScreen; завершение refs 53/54/55 — состав утверждённой
сметы в итоговом отчёте, факты в диалоге подтверждения, карточка успеха по ref 55; фото refs 46/52 —
счётчик и mint-подсказки до/после. Профиль ref 66 — порядок групп меню и «Мои специализации».
Детали и evidence-тройки: `design/verification/pro/MATRIX.md`. Статусы ниже не повышаются до
VISUAL_VERIFIED без здорового DEV-захвата (попытка 2026-12-14, run 49406562288 — инфра-падение GPU-эмулятора).

## Правила поверх макетов (приоритет над референсами)

- OTP строго 6 цифр (серверная длина Keycloak, ADR-009); 4 клетки в макетах — ошибка дизайна.
- Нижняя навигация строго 4 вкладки: Главная / Заказы / Расписание / Профиль. Уведомления — через колокольчик в шапке.
- Подключение мастера к компании выполняет Control (линк subject); самоподключения нет. Деактивированный (active=false) мастер получает 403 `specialist_deactivated` на всех Pro API.
- Pro не видит consumer identity (имя/телефон/subject) — существующее доменное правило; экран 34 показывает адрес и маршрут.
- Доход/выплаты/кошелёк/поиск заказов/самостоятельная специализация из макетов не реализуются (вне MVP).
- Статусы заказов не выдумываются: assigned→accepted→en_route→arrived→in_progress→completed (backend state machine).

## Backend-срез (PR «pro workspace api», API 1.28.0, 194 операции)

- `GET /pro/me`, `PUT /pro/availability` — профиль из линка специалиста, доступность своей смены.
- `GET /pro/reviews` — отзывы только по своим заказам; рейтинг в `/pro/me` считается по опубликованным Control отзывам.
- `GET /pro/disputes` + сообщения — Pro участник треда (V24 расширяет author_role), решение принимает Control.
- `GET|PUT /pro/support-requests` + сообщения; `POST /pro/jobs/{id}/reschedule-request`, `POST /pro/jobs/{id}/problem` — запись через support_request + booking_event, решение компании через существующие reschedule/support сценарии.
- Сметы со строками: V23 `estimate_line` (service/material, qty×unit_price_tenge, сумма сверяется сервером, 422 `estimate_amount_mismatch`); легаси single-amount сохраняется.
- `cancelled` заказы видны мастеру в списке (история); причина отмены НЕ отдаётся Pro.
- Тесты: `ProWorkspaceApiTest` (4) + полный backend suite локально; ContractDrift 194.

## Таблица 88 экранов

| № | Экран | Референс | Route / UI state | Статус | API | Тесты | Ограничения |
|---|---|---|---|---|---|---|---|
| 1 | Splash Screen | WhatsApp Image 2026-12-12 at 22.22.27 (3).jpeg | SplashScreen (существ.) | IMPLEMENTED | существующие | — Pixel audit 2026-12-14: DESIGN_LOCAL_VERIFIED (`design/verification/pro/ref01-splash.jpg`). |
| 2 | Вход по номеру телефона | WhatsApp Image 2026-12-12 at 22.22.27 (1).jpeg | SignInScreen (существ.) | IMPLEMENTED | существующие | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref02-signin-phone.jpg` (capture `pro02` через фейковую IdentitySession; флаг-селектор и кнопка — shared package).
| 3 | Подтверждение шестизначного SMS-кода | WhatsApp Image 2026-12-12 at 22.22.27 (2).jpeg | phone_signin OTP 6 цифр (существ.) | IMPLEMENTED | существующие | — | В референсе 4 цифры — ошибка макета; используется серверная длина 6 (ADR-009). | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref03-signin-otp.jpg` (capture `pro03` с инжектнутым challenge; 6 цифр по серверу, не 4 как в макете). Волна 26: OTP-ячейки в shared пакете (адаптивно по длине кода сервера, 6 на DEV); evidence `ref03-signin-otp.jpg` переснята.
| 4 | Регистрация профиля мастера | — | состояние sign-in (аккаунт создаётся Keycloak) | IMPLEMENTED | существующие | — | Аккаунт создаёт Keycloak при первом входе; отдельного экрана регистрации в Identity нет. |
| 5 | Ожидание подключения к компании | WhatsApp Image 2026-12-12 at 22.22.26.jpeg | state: not-linked + ожидание (новый) | IMPLEMENTED | 403 not_a_specialist | backend: ProWorkspaceApiTest (коды доступа) |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref05-waiting.jpg` (capture `pro05`).
| 6 | Мастер успешно подключён к компании | WhatsApp Image 2026-12-12 at 22.22.27.jpeg | state после линка: баннер/дашборд (новый) | IMPLEMENTED | GET /pro/me | — |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref06-linked.jpg` (capture `pro06`, экран успеха после invite-accept; строка «Проверенная компания» отсутствует — нет поля в ProMe).
| 7 | Аккаунт не привязан к компании | WhatsApp Image 2026-12-12 at 22.22.27 (4).jpeg | state: not-linked (существ. ZStateView) | IMPLEMENTED | 403 not_a_specialist | — |  |
| 8 | Доступ к аккаунту ограничен | WhatsApp Image 2026-12-12 at 22.22.28 (1).jpeg | state: restricted (новый, код доступа) | IMPLEMENTED | — | — | Закрыт в #377 (`8f9c6d6f`): backend `403 account_restricted` (API 1.53.0, V34 `specialist.restricted`, ADR-011; ставит только Control `PUT /control/specialists/{id}/restriction`, поддержка при этом работает), экран `RestrictedState` по референсу (полноэкранный в shell, есть в Dashboard/Jobs/Schedule, кнопка в поддержку + retry). Локальный harness-скриншот с фейк-данными совпал с референсом; DESIGN_VERIFIED ждёт здорового GH capture (нужна restricted-фикстура на DEV через новый Control-эндпоинт). |
| 9 | Мастер деактивирован компанией | WhatsApp Image 2026-12-12 at 22.22.28.jpeg | state: specialist_deactivated (новый) | IMPLEMENTED | 403 specialist_deactivated | backend: ProWorkspaceApiTest |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref09-deactivated.jpg` (capture `pro09`).
| 10 | Dashboard мастера | WhatsApp Image 2026-12-12 at 22.22.29 (1).jpeg | Tab Главная (новый DashboardScreen) | IMPLEMENTED | — | — | Rebuilt to the reference (2026-12-14): emerald sparkle + ZANGAR/PRO pill header with red-dot bell, «Главная» title, master row (initials avatar — no photo API/licensed photo exists, documented deviation; specialty from `GET /pro/me` API 1.46.0, partner name fallback), big emerald availability card, pastel-green today tiles (assigned/in-work/done from real jobs) with «Смотреть все» -> Orders tab, next-job card with icon tile/address/time rows and a full-width open button. Pixel audit 2026-12-14: headless capture compared side-by-side with the JPEG (`design/verification/pro/ref10-home.jpg`), visual status DESIGN_LOCAL_VERIFIED (initials avatar and Material icon glyphs are accepted deviations); DESIGN_VERIFIED needs a device capture. |
| 11 | Сводка заказов за сегодня | WhatsApp Image 2026-12-12 at 22.22.29 (4).jpeg | блок сводки Dashboard (новый) | IMPLEMENTED | — | — |  |
| 12 | Переключение статуса доступности | WhatsApp Image 2026-12-12 at 22.22.30.jpeg | switch доступности Dashboard (новый) | IMPLEMENTED | PUT /pro/availability | backend: ProWorkspaceApiTest |  |
| 13 | Мастер недоступен для новых заказов | WhatsApp Image 2026-12-12 at 22.22.29.jpeg | state доступности Dashboard (новый) | IMPLEMENTED | — | — |  |
| 14 | Новый назначенный заказ — уведомление | WhatsApp Image 2026-12-12 at 22.22.29 (2).jpeg | баннер нового заказа Dashboard (новый) | IMPLEMENTED | — | — |  |
| 15 | Центр уведомлений | WhatsApp Image 2026-12-12 at 22.22.29 (3).jpeg | NotificationsScreen route из шапки (существ. view) | IMPLEMENTED | GET /pro/notifications | — |  | Волна 20: заголовки уведомлений приведены к формулировкам макета (ntf_* RU/KK/EN); evidence `ref15-notifications.jpg` переснята. Волна 21: тап по уведомлению открывает заказ (bookingId → свежий job из списка); evidence `ref15-notifications.jpg` без изменений визуала. Волна 24: orderNumber в фиде уведомлений (API 1.72.0) — тела карточек с номером заказа как в макете; evidence `ref15-notifications.jpg` переснята. Волна 27: street/apartment в фиде (API 1.75.0) — вторая строка адреса на assign-карточке как в макете; evidence `ref15-notifications.jpg` переснята. Волна 28: detail события в фиде (API 1.78.0) — вторая строка времени переноса на reschedule-карточке; evidence `ref15-notifications.jpg` переснята.
| 16 | Все заказы | WhatsApp Image 2026-12-12 at 22.22.30 (4).jpeg | Tab Заказы сегмент Все (новый) | IMPLEMENTED | GET /pro/jobs | — Pixel audit 2026-12-14: DESIGN_LOCAL_VERIFIED (`design/verification/pro/ref16-orders.jpg`); refs 17/18/19 card variants DESIGN_IN_PROGRESS. |
| 17 | Новые назначенные заказы | WhatsApp Image 2026-12-12 at 22.22.31.jpeg | сегмент Новые (новый) | IMPLEMENTED | — | — |  |
| 18 | Активные заказы | WhatsApp Image 2026-12-12 at 22.22.30 (3).jpeg | сегмент Активные (JobsScreen существ.) | IMPLEMENTED | существующие | — |  |
| 19 | История заказов | WhatsApp Image 2026-12-12 at 22.22.31 (1).jpeg | сегмент История (JobsScreen существ.) | IMPLEMENTED | существующие | — |  |
| 20 | Фильтрация заказов | WhatsApp Image 2026-12-12 at 22.22.30 (1).jpeg | BottomSheet фильтра (новый) | IMPLEMENTED | — | — |  |
| 21 | Детали нового заказа | WhatsApp Image 2026-12-12 at 22.22.30 (2).jpeg | JobScreen assigned (существ.) | IMPLEMENTED | существующие | — |  | Волна 11: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref21-job.jpg` (capture `pro21`; одиночная карточка assigned, баннер сохранён; строки категории и чата нет в контракте). Волна 18: slotEnd (API 1.69.0) — дата показывает диапазон «14:00 – 16:00» когда сервер прислал конец слота.
| 22 | Подтверждение назначения | WhatsApp Image 2026-12-12 at 22.22.31 (4).jpeg | диалог подтверждения accept (новый) | IMPLEMENTED | — | — |  |
| 23 | Отказ от назначения | WhatsApp Image 2026-12-12 at 22.22.31 (3).jpeg | полноэкранный `_DeclineScreen` (волна 8) | IMPLEMENTED | `POST /pro/jobs/{id}/decline` + `ProDeclineRequest` (API 1.57.0) | backend: `LifecycleApiTest.proDeclineWithReasonStoresDetailOnTheEvent`; flutter: decline flow widget test | Визуально: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref23-decline.jpg` (capture `pro23`, два круга сравнения; счётчик комментария 0/240 вместо мока 0/500 — лимит audit-event detail ≤300 в БД) |
| 24 | Детали активного заказа | WhatsApp Image 2026-12-12 at 22.22.32.jpeg | JobScreen (существ.) | IMPLEMENTED | существующие | — | Rebuilt top part to the reference (2026-12-14): order-number header card with status pill, service tile, date/time fact, separate address card (map), client card with masked name + B2 call button, description and materials cards. Earlier committed screenshots predate this rebuild; DESIGN_VERIFIED pending a healthy capture run. Pixel audit 2026-12-14: DESIGN_LOCAL_VERIFIED top part (`design/verification/pro/ref24-job.jpg`). |
| 25 | Отменённый заказ | WhatsApp Image 2026-12-12 at 22.22.31 (2).jpeg | JobScreen cancelled (новый; статус в списке) | IMPLEMENTED | — | — |  | Волна 12: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref25-cancelled.jpg` (capture `pro25`).
| 26 | Адрес клиента на карте | WhatsApp Image 2026-12-12 at 22.22.32 (1).jpeg | карта адреса (новый, flutter_map как в Client) | IMPLEMENTED | — | — | Карта устарела устаревшими тайлами в макете; используется flutter_map, как в Client. | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref26-map.jpg` (capture `pro26`; принята компоновка ref 26 как first-variant, ref 27 остался вариантом).
| 27 | Маршрут до клиента | WhatsApp Image 2026-12-12 at 22.22.32 (3).jpeg | JobMapScreen: карта + маршрут SDK + чип расстояния + карточка заказа + «Начать маршрут» | IMPLEMENTED (DESIGN_LOCAL_VERIFIED) | device GPS + KUNDE Maps routing | workspace_test | Кнопка «слои» не воспроизведена (в SDK нет слоёв); маркер назначения — нативный круг SDK, а не пин-дом. См. design/verification/VISUAL_MATRIX.md |
| 28 | Подтверждение выезда | WhatsApp Image 2026-12-12 at 22.22.32 (4).jpeg | диалог подтверждения depart (новый) | IMPLEMENTED | — | — |  |
| 29 | Статус «В пути» | WhatsApp Image 2026-12-12 at 22.22.33 (3).jpeg | JobScreen en_route (существ.) | IMPLEMENTED | существующие | — |  | Волна 22: полоса карты под степпером (ref 29) открывает реальный экран маршрута; живой линии маршрута и ETA нет — нет геолокационного плеча в контракте.
| 30 | Подтверждение прибытия | WhatsApp Image 2026-12-12 at 22.22.33.jpeg | диалог подтверждения arrive (новый) | IMPLEMENTED | — | — |  |
| 31 | Статус «На месте» | WhatsApp Image 2026-12-12 at 22.22.33 (4).jpeg | JobScreen arrived (существ.) | IMPLEMENTED | существующие | — |  |
| 32 | Начало выполнения работ | WhatsApp Image 2026-12-12 at 22.22.33 (2).jpeg | диалог подтверждения start (новый) | IMPLEMENTED | — | — |  |
| 33 | Статус «В работе» | WhatsApp Image 2026-12-12 at 22.22.32 (2).jpeg | JobScreen in_progress (существ.) | IMPLEMENTED | существующие | — |  | Волна 19: startedAt (API 1.70.0) — таймер чипа «Работа выполняется» показывает реальное elapsed-время вместо заглушки; evidence `ref33-job.jpg` переснята. Волна 23: таймстампы шагов (acceptedAt/enRouteAt/arrivedAt, API 1.71.0) под степпером; evidence `ref33-job.jpg` переснята.
| 34 | Информация о клиенте и связь с ним | WhatsApp Image 2026-12-12 at 22.22.33 (1).jpeg | карточка клиента в JobScreen (новый, без телефона/имени) | IMPLEMENTED | POST /pro/jobs/{id}/call (API 1.50.0) | backend: ProWorkspaceApiTest.proCanRequestCallForOwnJobOnly | Телефон по-прежнему не экспонируется Pro (доменное правило); вместо номера — маскированное имя (B2) и call-through сессия `POST /pro/jobs/{id}/call` (mock на DEV). Кнопка чата из референса не построена: чат-контракта consumer↔Pro нет, треды — consumer↔Control. |
| 35 | Возникла проблема при выполнении заказа | WhatsApp Image 2026-12-12 at 22.22.34 (1).jpeg | sheet проблемы POST /pro/jobs/{id}/problem (новый) | IMPLEMENTED | POST /pro/jobs/{id}/problem | backend: ProWorkspaceApiTest |  |
| 36 | Запрос переноса даты и времени | WhatsApp Image 2026-12-12 at 22.22.33 (5).jpeg | sheet запроса переноса (новый) | IMPLEMENTED | POST /pro/jobs/{id}/reschedule-request | backend: ProWorkspaceApiTest |  |
| 37 | Результат рассмотрения запроса на перенос | WhatsApp Image 2026-12-12 at 22.22.34.jpeg | детали обращения поддержки (новый) | IMPLEMENTED | GET /pro/support-requests/{id} + сообщения | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref37-reschedule-result.jpg` (capture `pro37`; отдельного экрана результата нет — решение приходит тредом поддержки, структурированного контракта нет).
| 38 | Создание сметы | WhatsApp Image 2026-12-12 at 22.22.34 (3).jpeg | EstimateEditor screen (новый) | IMPLEMENTED | POST /pro/jobs/{id}/estimates (lines) | backend: EstimateApiTest + ProWorkspaceApiTest (lines) |  |
| 39 | Добавление позиции в смету | WhatsApp Image 2026-12-12 at 22.22.34 (2).jpeg | строка редактора сметы (новый) | IMPLEMENTED | — | — |  | Волна 13: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref39-line-add.jpg` (capture `pro39` заполнен через реальный ввод; цена открывается с группировкой). Волна 14: цена группируется при вводе (_PriceGroupingFormatter, курсор по цифрам); evidence `ref39-line-add.jpg` переснята.
| 40 | Редактирование позиции сметы | WhatsApp Image 2026-12-12 at 22.22.35.jpeg | редактирование строки (новый) | IMPLEMENTED | — | — |  | Волна 13: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref40-line-edit.jpg` (capture `pro40`; цена открывается сгруппированной «12 000»).
| 41 | Предварительный просмотр сметы | WhatsApp Image 2026-12-12 at 22.22.35 (2).jpeg | preview сметы в редакторе (новый) | IMPLEMENTED | — | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref41-estimate-preview.jpg` (capture `pro41`; превью живёт внутри редактора, отдельного экрана нет). Волна 15: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref41-estimate-preview.jpg` (capture `pro41`; отдельный экран превью сметы, описания позиций отсутствуют — нет поля в модели).
| 42 | Отправка сметы клиенту | WhatsApp Image 2026-12-12 at 22.22.35 (1).jpeg | отправка из редактора (новый) | IMPLEMENTED | — | — |  |
| 43 | Ожидание согласования сметы | WhatsApp Image 2026-12-12 at 22.22.34 (4).jpeg | бейдж proposed в JobScreen (существ.) | IMPLEMENTED | существующие | — |  |
| 44 | Смета согласована | WhatsApp Image 2026-12-12 at 22.22.35 (4).jpeg | бейдж approved (существ.) | IMPLEMENTED | существующие | — |  |
| 45 | Смета отклонена — редактирование | WhatsApp Image 2026-12-12 at 22.22.35 (3).jpeg | новая смета после rejected (новый явный CTA) | IMPLEMENTED | — | — | Отклонённая смета финальна (доменное правило); мастер создаёт новую смету — существующий owner-сценарий. |
| 46 | Фото до начала работ | WhatsApp Image 2026-12-12 at 22.22.36 (4).jpeg | PhotosSection before (существ.) | IMPLEMENTED | существующие | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref46-photo-before.jpg` (capture `pro46`; inline-секция вместо отдельного экрана). Волна 25: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref46-photo-before.jpg` (capture `pro46` через entry-карточку заказа; отдельный экран вида фото).
| 47 | Камера — фотографирование результата | WhatsApp Image 2026-12-12 at 22.22.36.jpeg | image_picker camera (существ.) | IMPLEMENTED | существующие | — | Камера — системный picker, не кастомная камера макета. |
| 48 | Выбор фотографий из галереи | WhatsApp Image 2026-12-12 at 22.22.36 (1).jpeg | image_picker gallery (существ.) | IMPLEMENTED | существующие | — |  |
| 49 | Предварительный просмотр фотографии | WhatsApp Image 2026-12-12 at 22.22.36 (2).jpeg | preview фото (существ.) | IMPLEMENTED | существующие | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref49-photo-preview.jpg` (capture `pro49` с фейковым picker; диалог подтверждения вместо полноэкранного превью). Волна 17: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref49-photo-preview.jpg` (capture `pro49`; полноэкранное превью вместо диалога, полосы миниатюр и подписи нет — поток одного фото).
| 50 | Загрузка фотографий | WhatsApp Image 2026-12-12 at 22.22.36 (5).jpeg | прогресс загрузки (существ.) | IMPLEMENTED | существующие | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref50-photo-upload.jpg` (capture `pro50` с gated uploader; inline-прогресс вместо экрана загрузки).
| 51 | Ошибка загрузки фотографии | WhatsApp Image 2026-12-12 at 22.22.36 (3).jpeg | ошибка+retry фото (существ.) | IMPLEMENTED | существующие | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref51-photo-error.jpg` (capture `pro51` с падающим uploader; inline retry вместо модалки).
| 52 | Фото после выполнения работ | WhatsApp Image 2026-12-12 at 22.22.37 (3).jpeg | PhotosSection after (существ.) | IMPLEMENTED | существующие | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref52-photo-after.jpg` (capture `pro52`; inline-секция вместо отдельного экрана). Волна 25: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref52-photo-after.jpg` (capture `pro52` через entry-карточку заказа; отдельный экран вида фото).
| 53 | Итоговый отчёт о выполненной работе | WhatsApp Image 2026-12-12 at 22.22.37.jpeg | итоговая сводка перед complete (новый) | IMPLEMENTED | — | — |  | Волна 11: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref53-final-report.jpg` (capture `pro53`, полноэкранный отчёт; комментария мастера нет в контракте complete, пилюля показывает реальный статус).
| 54 | Подтверждение завершения заказа | WhatsApp Image 2026-12-12 at 22.22.37 (2).jpeg | диалог подтверждения complete (новый) | IMPLEMENTED | — | — |  | Волна 11: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref54-complete-confirm.jpg` (capture `pro54`; строки длительности нет — нет таймстампов в ProJob).
| 55 | Заказ успешно завершён | WhatsApp Image 2026-12-12 at 22.22.37 (1).jpeg | экран успеха после complete (новый) | IMPLEMENTED | — | — |  | Волна 11: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref55-completed.jpg` (capture `pro55`; медальон с лучами, пилюля «Завершён», иконки на кнопках).
| 56 | Календарь заказов | WhatsApp Image 2026-12-12 at 22.22.38 (3).jpeg | Tab Расписание: месяц (новый) | IMPLEMENTED | — | — | Коллажи #056/#057 — не отдельные экраны. | Волна 14: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref56-month.jpg` (capture `pro56` в нативном аспекте 400x800). Волна 16: заголовок месяца полным именем («Декабрь 2026»), легенда дополнена «Недоступен» при загруженном графике компании; evidence `ref56-month.jpg` переснята.
| 57 | Расписание на день | WhatsApp Image 2026-12-12 at 22.22.38 (4).jpeg | Tab Расписание: день (новый) | IMPLEMENTED | — | — |  | Волна 14: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref57-day.jpg` (capture `pro57` 369x800; дата полным месяцем, обрезка пилюли исправлена шрифтом 13.5 и паддингом 12). Волна 18: slotEnd (API 1.69.0) — карточки дня показывают диапазоны времени; evidence `ref57-day.jpg` переснята.
| 58 | Расписание на неделю | WhatsApp Image 2026-12-12 at 22.22.39.jpeg | Tab Расписание: неделя (новый) | IMPLEMENTED | — | — |  | Волна 14: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref58-week.jpg` (capture `pro58` 400x800; диапазон недели полным месяцем).
| 59 | Мой рабочий график | WhatsApp Image 2026-12-12 at 22.22.39 (1).jpeg | экран графика компании read-only (новый) | IMPLEMENTED | — | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref59-schedule.jpg` (capture `pro59`; перерывов/недоступных блоков нет в контракте графика компании).
| 60 | Управление доступностью | WhatsApp Image 2026-12-12 at 22.22.38 (2).jpeg | экран доступности (новый, API готов) | IMPLEMENTED | — | — | Рабочие дни/интервалы задаёт компания (Business); мастер меняет только свою доступность. | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref60-availability-form.jpg` (capture `pro60`; полная форма доступности — вариант ref 12, контракт только boolean).
| 61 | Отзывы клиентов | WhatsApp Image 2026-12-12 at 22.22.40 (3).jpeg | ReviewsScreen (новый) | IMPLEMENTED | GET /pro/reviews | backend: ProWorkspaceApiTest |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref61-reviews.jpg` (capture `pro61`; имён/фото авторов нет по приватности, per-star счётчиков нет в контракте). Волна 28: фильтр-чипы по звёздам (Все/5/4/3/1–2) при полном списке; evidence `ref61-reviews.jpg` переснята.
| 62 | Детали отзыва | WhatsApp Image 2026-12-12 at 22.22.39 (3).jpeg | детали отзыва (новый) | IMPLEMENTED | — | — |  |
| 63 | Рейтинг мастера | WhatsApp Image 2026-12-12 at 22.22.40 (1).jpeg | блок рейтинга в профиле/me (новый) | IMPLEMENTED | GET /pro/me (published rating) | — | #063 — повреждённый дубль, пропущен. |
| 64 | Список споров по моим заказам | WhatsApp Image 2026-12-12 at 22.22.40 (2).jpeg | DisputesScreen (новый) | IMPLEMENTED | GET /pro/disputes | backend: ProWorkspaceApiTest |  | Волна 12: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref64-disputes.jpg` (capture `pro64`; карточка приведена к референсу).
| 65 | Детали спора | WhatsApp Image 2026-12-12 at 22.22.40.jpeg | детали спора+сообщения (новый) | IMPLEMENTED | GET|POST /pro/disputes/{id}/messages | — | V22 проектировал тред consumer↔Control; по плану владельца Pro — участник треда, решение остаётся за Control (V24). |
| 66 | Профиль мастера | WhatsApp Image 2026-12-12 at 22.22.40 (5).jpeg | Tab Профиль (расширение существ.) | IMPLEMENTED | — | — | Перестроен по ref 66 в #374 (`da47577e`): emerald-банд с идентичностью, группы строк, pill «Подтверждена» (реальный `verified` из API 1.52.0), «Расписание» с живым «Сегодня: N заказ(а)», язык/тема — bottom-sheet; локальный harness-скриншот с фейк-данными совпал с референсом сверху донизу — DESIGN_VERIFIED ждёт здорового GH capture. | Волна 13: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref66-profile.jpg` (capture `pro66` с засеянными specialty/rating/completedJobs — подзаголовок специальности и пилюля рейтинга подтверждены). Волна 20: счётчик в шапке профиля сокращён до «128 заказов» как в макете; evidence `ref66-profile.jpg` переснята.
| 67 | Редактирование личных данных | WhatsApp Image 2026-12-12 at 22.22.41 (2).jpeg | экран личных данных read-only (новый) | IMPLEMENTED | — | — | Имя специалиста ведёт компания (Business/Control); Pro не редактирует линку и компанию. | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref67-my-data.jpg` (read-only по контракту: полей фамилии/телефона/email/фото в ProMe нет).
| 68 | Информация о компании | WhatsApp Image 2026-12-12 at 22.22.41 (4).jpeg | экран компании из /pro/me (новый) | IMPLEMENTED | GET /pro/me | — |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref68-company.jpg` (реквизиты/контакты компании отсутствуют в ProMe — показано только имя).
| 69 | Моя специализация | WhatsApp Image 2026-12-12 at 22.22.41 (3).jpeg | экран специализации read-only (новый) | IMPLEMENTED | — | — | В модели специалиста нет специализаций/навыков: экран read-only из данных компании, не выдумываем. | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref69-specialization.jpg` (experienceYears добавлен в API 1.57.0; категорий/навыков в контракте нет).
| 70 | Настройки приложения | WhatsApp Image 2026-12-12 at 22.22.42.jpeg | секция настроек профиля (существ. частично) | IMPLEMENTED | — | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `ref71-language.jpg`/`ref72-theme.jpg` (отдельного экрана настроек нет; тумблеры ref 70 без контракта — не фейкуются).
| 71 | Выбор языка | WhatsApp Image 2026-12-12 at 22.22.42 (1).jpeg | выбор языка (существ. сегменты) | IMPLEMENTED | существующие | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref71-language.jpg` (capture `pro71`; bottom sheet вместо полноэкранного выбора).
| 72 | Выбор темы | WhatsApp Image 2026-12-12 at 22.22.42 (3).jpeg | выбор темы (существ. сегменты) | IMPLEMENTED | существующие | — |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref72-theme.jpg` (capture `pro72`; bottom sheet вместо полноэкранного выбора).
| 73 | Безопасность аккаунта | WhatsApp Image 2026-12-12 at 22.22.41.jpeg | экран безопасности (новый) | IMPLEMENTED | — | — | Пароли/2FA — Keycloak; приложение не хранит пароль. | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref73-security.jpg` (смена пароля/2FA/биометрия/сессии отсутствуют в контракте — не фейкуются).
| 74 | Управление Passkey | WhatsApp Image 2026-12-12 at 22.22.42 (4).jpeg | экран Passkey (новый) | IMPLEMENTED | — | — | Passkey — возможности zangar_identity/Keycloak; экран не имитирует ключи при отсутствии API. | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref74-passkey.jpg` (capture `pro74`; реестра ключей нет в SDK — честный hero+info, без фейкового списка).
| 75 | Активные устройства | WhatsApp Image 2026-12-12 at 22.22.43 (1).jpeg | экран активных устройств (новый) | IMPLEMENTED | — | — | Список устройств — только если SDK даст сессии; иначе честное состояние текущей сессии. | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref75-devices.jpg` (capture `pro75`; только текущая сессия, списка устройств нет в SDK).
| 76 | Помощь и поддержка | WhatsApp Image 2026-12-12 at 22.22.41 (1).jpeg | экран помощи (новый) | IMPLEMENTED | — | — |  | Волна 12: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref76-help.jpg` (capture `pro76help`; hero, FAQ с иконками, CTA в поддержку; строки справочного центра нет — нет URL-конфига).
| 77 | Создание обращения | WhatsApp Image 2026-12-12 at 22.22.42 (5).jpeg | создание обращения (новый) | IMPLEMENTED | PUT /pro/support-requests/{id} | backend: ProWorkspaceApiTest |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref77-support-create.jpg` (темы и вложений нет в контракте создания Pro).
| 78 | Мои обращения | WhatsApp Image 2026-12-12 at 22.22.43.jpeg | список обращений (новый) | IMPLEMENTED | GET /pro/support-requests | — |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref78-support-list.jpg` (статусы контракта open/answered; человеческих номеров обращений нет).
| 79 | Детали обращения | WhatsApp Image 2026-12-12 at 22.22.43 (4).jpeg | детали обращения+сообщения (новый) | IMPLEMENTED | GET /pro/support-requests/{id}/messages | — |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref79-support-detail.jpg`.
| 80 | Подтверждение выхода из аккаунта | WhatsApp Image 2026-12-12 at 22.22.43 (5).jpeg | диалог подтверждения выхода (новый) | IMPLEMENTED | — | — |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref80-logout.jpg` (bottom sheet как на референсе).
| 81 | Нет назначенных заказов | WhatsApp Image 2026-12-12 at 22.22.44 (5).jpeg | empty state сегмента Новые (новый) | IMPLEMENTED | — | — |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref81-empty-fresh.jpg`.
| 82 | Нет активных заказов | WhatsApp Image 2026-12-12 at 22.22.44 (2).jpeg | empty state Активные (существ.) | IMPLEMENTED | существующие | — |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref82-empty-active.jpg`.
| 83 | История заказов пуста | WhatsApp Image 2026-12-12 at 22.22.44 (3).jpeg | empty state История (существ.) | IMPLEMENTED | существующие | — |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref83-empty-history.jpg`.
| 84 | Нет уведомлений | WhatsApp Image 2026-12-12 at 22.22.44 (4).jpeg | empty notifications (существ.) | IMPLEMENTED | существующие | — |  |
| 85 | Нет отзывов | WhatsApp Image 2026-12-12 at 22.22.44.jpeg | empty отзывов (новый) | IMPLEMENTED | — | — |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref85-empty-reviews.jpg`.
| 86 | Нет подключения к интернету | WhatsApp Image 2026-12-12 at 22.22.44 (1).jpeg | offline state (ZOfflineState, новый в местах) | IMPLEMENTED | — | — |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref86-offline.jpg`.
| 87 | Ошибка сервера | WhatsApp Image 2026-12-12 at 22.22.44 (7).jpeg | error state (существ.) | IMPLEMENTED | существующие | — |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref87-error.jpg` (тексты server-error именно для этого состояния).
| 88 | Skeleton UI | WhatsApp Image 2026-12-12 at 22.22.44 (6).jpeg | ZSkeleton (существ.) | IMPLEMENTED | существующие | — |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref88-skeleton.jpg` (захват с gated list()).

## Инвентарь файлов референсов (порядок получения)

| План | Файл | Получен № | Примечание |
|---|---|---|---|
| 5 | WhatsApp Image 2026-12-12 at 22.22.26.jpeg | #001 |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref05-waiting.jpg` (capture `pro05`).
| 6 | WhatsApp Image 2026-12-12 at 22.22.27.jpeg | #002 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref06-linked.jpg` (capture `pro06`, экран успеха после invite-accept; строка «Проверенная компания» отсутствует — нет поля в ProMe).
| 2 | WhatsApp Image 2026-12-12 at 22.22.27 (1).jpeg | #003 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref02-signin-phone.jpg` (capture `pro02` через фейковую IdentitySession; флаг-селектор и кнопка — shared package).
| 3 | WhatsApp Image 2026-12-12 at 22.22.27 (2).jpeg | #004 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref03-signin-otp.jpg` (capture `pro03` с инжектнутым challenge; 6 цифр по серверу, не 4 как в макете). Волна 26: OTP-ячейки в shared пакете (адаптивно по длине кода сервера, 6 на DEV); evidence `ref03-signin-otp.jpg` переснята.
| 1 | WhatsApp Image 2026-12-12 at 22.22.27 (3).jpeg | #005 |  |
| 7 | WhatsApp Image 2026-12-12 at 22.22.27 (4).jpeg | #006 |  |
| 9 | WhatsApp Image 2026-12-12 at 22.22.28.jpeg | #007 |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref09-deactivated.jpg` (capture `pro09`).
| 8 | WhatsApp Image 2026-12-12 at 22.22.28 (1).jpeg | #008 |  |
| 13 | WhatsApp Image 2026-12-12 at 22.22.29.jpeg | #009 |  |
| 10 | WhatsApp Image 2026-12-12 at 22.22.29 (1).jpeg | #010 |  |
| 14 | WhatsApp Image 2026-12-12 at 22.22.29 (2).jpeg | #011 |  |
| 15 | WhatsApp Image 2026-12-12 at 22.22.29 (3).jpeg | #012 |  | Волна 20: заголовки уведомлений приведены к формулировкам макета (ntf_* RU/KK/EN); evidence `ref15-notifications.jpg` переснята. Волна 21: тап по уведомлению открывает заказ (bookingId → свежий job из списка); evidence `ref15-notifications.jpg` без изменений визуала. Волна 24: orderNumber в фиде уведомлений (API 1.72.0) — тела карточек с номером заказа как в макете; evidence `ref15-notifications.jpg` переснята. Волна 27: street/apartment в фиде (API 1.75.0) — вторая строка адреса на assign-карточке как в макете; evidence `ref15-notifications.jpg` переснята. Волна 28: detail события в фиде (API 1.78.0) — вторая строка времени переноса на reschedule-карточке; evidence `ref15-notifications.jpg` переснята.
| 11 | WhatsApp Image 2026-12-12 at 22.22.29 (4).jpeg | #013 |  |
| 12 | WhatsApp Image 2026-12-12 at 22.22.30.jpeg | #014 |  |
| 20 | WhatsApp Image 2026-12-12 at 22.22.30 (1).jpeg | #015 |  |
| 21 | WhatsApp Image 2026-12-12 at 22.22.30 (2).jpeg | #016 |  | Волна 11: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref21-job.jpg` (capture `pro21`; одиночная карточка assigned, баннер сохранён; строки категории и чата нет в контракте). Волна 18: slotEnd (API 1.69.0) — дата показывает диапазон «14:00 – 16:00» когда сервер прислал конец слота.
| 18 | WhatsApp Image 2026-12-12 at 22.22.30 (3).jpeg | #017 |  |
| 16 | WhatsApp Image 2026-12-12 at 22.22.30 (4).jpeg | #018 |  |
| 17 | WhatsApp Image 2026-12-12 at 22.22.31.jpeg | #019 |  |
| 19 | WhatsApp Image 2026-12-12 at 22.22.31 (1).jpeg | #020 |  |
| 25 | WhatsApp Image 2026-12-12 at 22.22.31 (2).jpeg | #021 |  | Волна 12: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref25-cancelled.jpg` (capture `pro25`).
| 23 | WhatsApp Image 2026-12-12 at 22.22.31 (3).jpeg | #022 |  |
| 22 | WhatsApp Image 2026-12-12 at 22.22.31 (4).jpeg | #023 |  |
| 24 | WhatsApp Image 2026-12-12 at 22.22.32.jpeg | #024 |  |
| 26 | WhatsApp Image 2026-12-12 at 22.22.32 (1).jpeg | #025 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref26-map.jpg` (capture `pro26`; принята компоновка ref 26 как first-variant, ref 27 остался вариантом).
| 33 | WhatsApp Image 2026-12-12 at 22.22.32 (2).jpeg | #026 |  | Волна 19: startedAt (API 1.70.0) — таймер чипа «Работа выполняется» показывает реальное elapsed-время вместо заглушки; evidence `ref33-job.jpg` переснята. Волна 23: таймстампы шагов (acceptedAt/enRouteAt/arrivedAt, API 1.71.0) под степпером; evidence `ref33-job.jpg` переснята.
| 27 | WhatsApp Image 2026-12-12 at 22.22.32 (3).jpeg | #027 |  |
| 28 | WhatsApp Image 2026-12-12 at 22.22.32 (4).jpeg | #028 |  |
| 28 | WhatsApp Image 2026-12-12 at 22.22.32 (5).jpeg | #029 |  |
| 30 | WhatsApp Image 2026-12-12 at 22.22.33.jpeg | #030 |  |
| 34 | WhatsApp Image 2026-12-12 at 22.22.33 (1).jpeg | #031 |  |
| 32 | WhatsApp Image 2026-12-12 at 22.22.33 (2).jpeg | #032 |  |
| 29 | WhatsApp Image 2026-12-12 at 22.22.33 (3).jpeg | #033 |  | Волна 22: полоса карты под степпером (ref 29) открывает реальный экран маршрута; живой линии маршрута и ETA нет — нет геолокационного плеча в контракте.
| 31 | WhatsApp Image 2026-12-12 at 22.22.33 (4).jpeg | #034 |  |
| 36 | WhatsApp Image 2026-12-12 at 22.22.33 (5).jpeg | #035 |  |
| 37 | WhatsApp Image 2026-12-12 at 22.22.34.jpeg | #036 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref37-reschedule-result.jpg` (capture `pro37`; отдельного экрана результата нет — решение приходит тредом поддержки, структурированного контракта нет).
| 35 | WhatsApp Image 2026-12-12 at 22.22.34 (1).jpeg | #037 |  |
| 39 | WhatsApp Image 2026-12-12 at 22.22.34 (2).jpeg | #038 |  | Волна 13: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref39-line-add.jpg` (capture `pro39` заполнен через реальный ввод; цена открывается с группировкой). Волна 14: цена группируется при вводе (_PriceGroupingFormatter, курсор по цифрам); evidence `ref39-line-add.jpg` переснята.
| 38 | WhatsApp Image 2026-12-12 at 22.22.34 (3).jpeg | #039 |  |
| 43 | WhatsApp Image 2026-12-12 at 22.22.34 (4).jpeg | #040 |  |
| 40 | WhatsApp Image 2026-12-12 at 22.22.35.jpeg | #041 |  | Волна 13: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref40-line-edit.jpg` (capture `pro40`; цена открывается сгруппированной «12 000»).
| 42 | WhatsApp Image 2026-12-12 at 22.22.35 (1).jpeg | #042 |  |
| 41 | WhatsApp Image 2026-12-12 at 22.22.35 (2).jpeg | #043 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref41-estimate-preview.jpg` (capture `pro41`; превью живёт внутри редактора, отдельного экрана нет). Волна 15: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref41-estimate-preview.jpg` (capture `pro41`; отдельный экран превью сметы, описания позиций отсутствуют — нет поля в модели).
| 45 | WhatsApp Image 2026-12-12 at 22.22.35 (3).jpeg | #044 |  |
| 44 | WhatsApp Image 2026-12-12 at 22.22.35 (4).jpeg | #045 |  |
| 47 | WhatsApp Image 2026-12-12 at 22.22.36.jpeg | #046 |  |
| 48 | WhatsApp Image 2026-12-12 at 22.22.36 (1).jpeg | #047 |  |
| 49 | WhatsApp Image 2026-12-12 at 22.22.36 (2).jpeg | #048 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref49-photo-preview.jpg` (capture `pro49` с фейковым picker; диалог подтверждения вместо полноэкранного превью). Волна 17: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref49-photo-preview.jpg` (capture `pro49`; полноэкранное превью вместо диалога, полосы миниатюр и подписи нет — поток одного фото).
| 51 | WhatsApp Image 2026-12-12 at 22.22.36 (3).jpeg | #049 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref51-photo-error.jpg` (capture `pro51` с падающим uploader; inline retry вместо модалки).
| 46 | WhatsApp Image 2026-12-12 at 22.22.36 (4).jpeg | #050 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref46-photo-before.jpg` (capture `pro46`; inline-секция вместо отдельного экрана). Волна 25: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref46-photo-before.jpg` (capture `pro46` через entry-карточку заказа; отдельный экран вида фото).
| 50 | WhatsApp Image 2026-12-12 at 22.22.36 (5).jpeg | #051 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref50-photo-upload.jpg` (capture `pro50` с gated uploader; inline-прогресс вместо экрана загрузки).
| 53 | WhatsApp Image 2026-12-12 at 22.22.37.jpeg | #052 |  | Волна 11: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref53-final-report.jpg` (capture `pro53`, полноэкранный отчёт; комментария мастера нет в контракте complete, пилюля показывает реальный статус).
| 55 | WhatsApp Image 2026-12-12 at 22.22.37 (1).jpeg | #053 |  | Волна 11: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref55-completed.jpg` (capture `pro55`; медальон с лучами, пилюля «Завершён», иконки на кнопках).
| 54 | WhatsApp Image 2026-12-12 at 22.22.37 (2).jpeg | #054 |  | Волна 11: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref54-complete-confirm.jpg` (capture `pro54`; строки длительности нет — нет таймстампов в ProJob).
| 52 | WhatsApp Image 2026-12-12 at 22.22.37 (3).jpeg | #055 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref52-photo-after.jpg` (capture `pro52`; inline-секция вместо отдельного экрана). Волна 25: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref52-photo-after.jpg` (capture `pro52` через entry-карточку заказа; отдельный экран вида фото).
| 56–60 | WhatsApp Image 2026-12-12 at 22.22.38.jpeg | #056 | коллаж расписания с лентой дат |
| 56–60 | WhatsApp Image 2026-12-12 at 22.22.38 (1).jpeg | #057 | коллаж расписания с сеткой месяца и часовым поясом |
| 60 | WhatsApp Image 2026-12-12 at 22.22.38 (2).jpeg | #058 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref60-availability-form.jpg` (capture `pro60`; полная форма доступности — вариант ref 12, контракт только boolean).
| 56 | WhatsApp Image 2026-12-12 at 22.22.38 (3).jpeg | #059 |  | Волна 14: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref56-month.jpg` (capture `pro56` в нативном аспекте 400x800). Волна 16: заголовок месяца полным именем («Декабрь 2026»), легенда дополнена «Недоступен» при загруженном графике компании; evidence `ref56-month.jpg` переснята.
| 57 | WhatsApp Image 2026-12-12 at 22.22.38 (4).jpeg | #060 |  | Волна 14: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref57-day.jpg` (capture `pro57` 369x800; дата полным месяцем, обрезка пилюли исправлена шрифтом 13.5 и паддингом 12). Волна 18: slotEnd (API 1.69.0) — карточки дня показывают диапазоны времени; evidence `ref57-day.jpg` переснята.
| 58 | WhatsApp Image 2026-12-12 at 22.22.39.jpeg | #061 |  | Волна 14: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref58-week.jpg` (capture `pro58` 400x800; диапазон недели полным месяцем).
| 59 | WhatsApp Image 2026-12-12 at 22.22.39 (1).jpeg | #062 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref59-schedule.jpg` (capture `pro59`; перерывов/недоступных блоков нет в контракте графика компании).
| 16–20? | WhatsApp Image 2026-12-12 at 22.22.39 (2).jpeg | #063 | список заказов с искажённым текстом, точный вариант не определён |
| 62 | WhatsApp Image 2026-12-12 at 22.22.39 (3).jpeg | #064 |  |
| 65 | WhatsApp Image 2026-12-12 at 22.22.40.jpeg | #065 |  |
| 63 | WhatsApp Image 2026-12-12 at 22.22.40 (1).jpeg | #066 |  |
| 64 | WhatsApp Image 2026-12-12 at 22.22.40 (2).jpeg | #067 |  | Волна 12: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref64-disputes.jpg` (capture `pro64`; карточка приведена к референсу).
| 61 | WhatsApp Image 2026-12-12 at 22.22.40 (3).jpeg | #068 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref61-reviews.jpg` (capture `pro61`; имён/фото авторов нет по приватности, per-star счётчиков нет в контракте). Волна 28: фильтр-чипы по звёздам (Все/5/4/3/1–2) при полном списке; evidence `ref61-reviews.jpg` переснята.
| 70 | WhatsApp Image 2026-12-12 at 22.22.40 (4).jpeg | #069 | вариант настроек уведомлений (часть №70) | Волна 12: DESIGN_IN_PROGRESS, evidence `ref71-language.jpg`/`ref72-theme.jpg` (отдельного экрана настроек нет; тумблеры ref 70 без контракта — не фейкуются).
| 66 | WhatsApp Image 2026-12-12 at 22.22.40 (5).jpeg | #070 |  | Волна 13: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref66-profile.jpg` (capture `pro66` с засеянными specialty/rating/completedJobs — подзаголовок специальности и пилюля рейтинга подтверждены). Волна 20: счётчик в шапке профиля сокращён до «128 заказов» как в макете; evidence `ref66-profile.jpg` переснята.
| 73 | WhatsApp Image 2026-12-12 at 22.22.41.jpeg | #071 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref73-security.jpg` (смена пароля/2FA/биометрия/сессии отсутствуют в контракте — не фейкуются).
| 76 | WhatsApp Image 2026-12-12 at 22.22.41 (1).jpeg | #072 |  | Волна 12: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref76-help.jpg` (capture `pro76help`; hero, FAQ с иконками, CTA в поддержку; строки справочного центра нет — нет URL-конфига).
| 67 | WhatsApp Image 2026-12-12 at 22.22.41 (2).jpeg | #073 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref67-my-data.jpg` (read-only по контракту: полей фамилии/телефона/email/фото в ProMe нет).
| 69 | WhatsApp Image 2026-12-12 at 22.22.41 (3).jpeg | #074 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref69-specialization.jpg` (experienceYears добавлен в API 1.57.0; категорий/навыков в контракте нет).
| 68 | WhatsApp Image 2026-12-12 at 22.22.41 (4).jpeg | #075 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref68-company.jpg` (реквизиты/контакты компании отсутствуют в ProMe — показано только имя).
| 70 | WhatsApp Image 2026-12-12 at 22.22.42.jpeg | #076 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `ref71-language.jpg`/`ref72-theme.jpg` (отдельного экрана настроек нет; тумблеры ref 70 без контракта — не фейкуются).
| 71 | WhatsApp Image 2026-12-12 at 22.22.42 (1).jpeg | #077 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref71-language.jpg` (capture `pro71`; bottom sheet вместо полноэкранного выбора).
| 71 | WhatsApp Image 2026-12-12 at 22.22.42 (2).jpeg | #078 | вариант выбора языка | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref71-language.jpg` (capture `pro71`; bottom sheet вместо полноэкранного выбора).
| 72 | WhatsApp Image 2026-12-12 at 22.22.42 (3).jpeg | #079 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref72-theme.jpg` (capture `pro72`; bottom sheet вместо полноэкранного выбора).
| 74 | WhatsApp Image 2026-12-12 at 22.22.42 (4).jpeg | #080 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref74-passkey.jpg` (capture `pro74`; реестра ключей нет в SDK — честный hero+info, без фейкового списка).
| 77 | WhatsApp Image 2026-12-12 at 22.22.42 (5).jpeg | #081 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref77-support-create.jpg` (темы и вложений нет в контракте создания Pro).
| 78 | WhatsApp Image 2026-12-12 at 22.22.43.jpeg | #082 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref78-support-list.jpg` (статусы контракта open/answered; человеческих номеров обращений нет).
| 75 | WhatsApp Image 2026-12-12 at 22.22.43 (1).jpeg | #083 |  | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref75-devices.jpg` (capture `pro75`; только текущая сессия, списка устройств нет в SDK).
| 72 | WhatsApp Image 2026-12-12 at 22.22.43 (2).jpeg | #084 | вариант выбора темы | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref72-theme.jpg` (capture `pro72`; bottom sheet вместо полноэкранного выбора).
| 74 | WhatsApp Image 2026-12-12 at 22.22.43 (3).jpeg | #085 | вариант Passkey | Волна 12: DESIGN_IN_PROGRESS, evidence `design/verification/pro/ref74-passkey.jpg` (capture `pro74`; реестра ключей нет в SDK — честный hero+info, без фейкового списка).
| 79 | WhatsApp Image 2026-12-12 at 22.22.43 (4).jpeg | #086 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref79-support-detail.jpg`.
| 80 | WhatsApp Image 2026-12-12 at 22.22.43 (5).jpeg | #087 |  | Волна 10: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref80-logout.jpg` (bottom sheet как на референсе).
| 85 | WhatsApp Image 2026-12-12 at 22.22.44.jpeg | #088 |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref85-empty-reviews.jpg`.
| 86 | WhatsApp Image 2026-12-12 at 22.22.44 (1).jpeg | #089 |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref86-offline.jpg`.
| 82 | WhatsApp Image 2026-12-12 at 22.22.44 (2).jpeg | #090 |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref82-empty-active.jpg`.
| 83 | WhatsApp Image 2026-12-12 at 22.22.44 (3).jpeg | #091 |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref83-empty-history.jpg`.
| 84 | WhatsApp Image 2026-12-12 at 22.22.44 (4).jpeg | #092 |  |
| 81 | WhatsApp Image 2026-12-12 at 22.22.44 (5).jpeg | #093 |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref81-empty-fresh.jpg`.
| 88 | WhatsApp Image 2026-12-12 at 22.22.44 (6).jpeg | #094 |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref88-skeleton.jpg` (захват с gated list()).
| 87 | WhatsApp Image 2026-12-12 at 22.22.44 (7).jpeg | #095 |  | Волна 9: DESIGN_LOCAL_VERIFIED, evidence `design/verification/pro/ref87-error.jpg` (тексты server-error именно для этого состояния).

## Flutter-срез (PR pro ui)

- Оболочка 4 вкладки (Главная/Заказы/Расписание/Профиль), уведомления за колокольчиком с бейджем непрочитанных.
- Dashboard: приветствие из /pro/me, доступность (optimistic + rollback), сводка сегодня, ближайший заказ, баннер нового назначения; состояния ожидания подключения и деактивации.
- Заказы: сегменты Все/Новые/Активные/История со счётчиками, поиск + период (фильтр-sheet), отменённые видны в Истории.
- Заказ: подтверждения всех действий, экран успеха после complete, баннер отмены, итоги перед завершением (счётчики фото + согласованная смета), строками смета в редакторе (service/material, qty, единица, цена), запрос переноса и репорт проблемы.
- Расписание: неделя/день по своим заказам + доступность + честная заметка про корпоративный график (Pro его не читает и не меняет).
- Профиль: серверный заголовок (рейтинг/отзывы/завершённые), отзывы, споры (тред, решение за Control), поддержка (создание/список/тред), компания и личные данные read-only, специализация read-only (в модели нет поля), безопасность/Passkey/устройства — честные инфо-экраны без выдуманных ключей/сессий (SDK не даёт API), помощь-FAQ, выход с подтверждением.
- Тесты: flutter analyze чист; 48 widget/unit тестов (2 пропуска по умолчанию оптин), включая новый workspace_test (дашборд/доступность/состояния аккаунта/фильтр/расписание/отзывы/споры/поддержка) и обновлённые сценарии сметы/подтверждений.

## Скриншоты

Реальные DEV-скриншоты Pro получены через `dev-app-login-capture.yml` (role=pro, `verify_pro=true`).

Актуальный набор: capture run **49026787203** (success) с APK run **49018769442** (main `c60dee0`),
артефакт `zangar-pro-signed-in-dev-49018769442`. APK SHA-256:
`18f571a0aa5c586e570ea25c8f2095811a2edde3be2f65849efff6b4ed1bb555`
(отдельный `app-release.apk` в артефакте `zangar-pro-dev-apk` того же run; debug-signed DEV).

Файлы (реальные DEV-данные фикстурного мастера +77019990003, русский, светлая+тёмная темы):

- `artifacts/screenshots/home-services/pro/light/10-home.png` — Главная (дашборд: доступность, баннер нового заказа, сводка, ближайший заказ)
- `artifacts/screenshots/home-services/pro/light/16-orders.png` — Заказы (сегменты, реальные статусы)
- `artifacts/screenshots/home-services/pro/light/57-schedule.png` — Расписание (режим Неделя/Месяц, карточка графика компании из API)
- `artifacts/screenshots/home-services/pro/light/66-profile.png` — Профиль (меню)
- `artifacts/screenshots/home-services/pro/dark/*.png` — те же экраны в тёмной теме

Предыдущий захват (run 49016180151) использовался для первого visual QA; найденные дельты
(клиппинг чипов дней, время 00:00 в заголовках, индиго-тинт селектов) исправлены в PR #239 и #251.
Экран карты (ref 26) и месяц расписания (ref 56) покрыты widget-тестами; sweep снимает 4 таба.
Остающиеся осознанные отклонения от макетов: sparkle-логотип фиолетовый (общий `ZangarSparkleMark`
из zangar_design — унификация бренда вне Pro-лейна); на экране клиента нет имени/телефона
(доменное правило); Passkey/устройства — честные инфо-экраны (SDK не даёт API);
restricted-аккаунт без отдельного backend-кода (generic 403-state).
Widget-тестовые рендеры скриншотами не считаются.

### UI E2E (настоящий прогон жизненного цикла в приложении)

`--verify-pro-lifecycle` (PR #262/#266/#270): скрипт входит по OTP, открывает первый
фикстурный заказ и нажимает каждую основную кнопку через диалог подтверждения на живом DEV.

- Run **49037754791** (success): заказ в статусе `arrived` доведён шагами старт→завершение.
- Run **49038193640** (success): заказ `[orders-demo:master_assigned]` в статусе `assigned`
  проведён через все 5 действий (accept→depart→arrive→start→complete) до экрана
  «Заказ успешно завершён»; кадры лежат в `artifacts/screenshots/home-services/pro/e2e/`
  (01-job-assigned … 07-done, 08-orders-after).
- Известная флака инфраструктуры: холодный Identity даёт первую попытку «No connection to the
  server» на отправке телефона (runs 49013928642/49019621757/49032337165), повтор с тёплым
  Identity проходит; uiautomator может отдавать заголовки карточек только в content-desc —
  матчер смотрит оба атрибута.
- Шаг карты внутри E2E (детур по тапу адреса, PR #303/#305/#312/#314): на swiftshader-эмуляторе
  нативная MapLibre-вьюха после открытия ведёт себя нестабильно (дамп деградирует до частичных
  узлов, экран карты неdetектируется) — детур сделан best-effort: таймаут логируется с
  debug-кадром, жизненный цикл продолжается. Подтверждение: run **49116069212** (success,
  заказ `[orders-demo:with_point]` доведён до завершения, детур пропущен по таймауту).
  Рендер карты на устройстве покрыт widget-тестом, live-тестами SDK и CI-сборкой APK;
  GPU-эмуляторная проверка MapLibre остаётся известной границей (как и у client-лейна #304).


## Realtime deviation, 2026-12-27
Ref 29 (en route): a location-sharing consent card sits between the route strip and the address card, and a "sharing is on / Stop" bar stays above the header while on. The reference has neither; ADR-021 requires explicit opt-in that is visible and reversible. The card pushes the address block below the fold. Compared in the local harness only; status unchanged.

## Фото проблемы от клиента на заказе (2026-12-31, ZANGAR-PRO)

Отклонение от refs 21 и 24: ни один референс не показывает фото клиента, а бэкенд отдаёт их назначенному мастеру
(`GET /api/v1/pro/jobs/{id}/problem-photos`). Добавлена карточка «Фото клиента» под карточкой заказа (без фото её нет),
по тапу — полный экран. Evidence: `design/verification/pro/ref21-client-photos.png`, `ref24-client-photos.png`
(capture `pro21-client-photos`, `pro24-client-photos`); на устройстве не проверено, статусы экранов не повышались.
