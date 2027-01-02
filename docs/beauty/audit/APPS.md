# Beauty: аудит приложений, общих пакетов и CI

Проверено по коду на `main` 7ebecaf. Тесты, сборки и анализаторы в этом аудите не запускались; DEV и устройства не проверялись. Факты о DEV взяты из `NEXT_TASK.md` и `docs/production/beauty/PROGRESS.md`.

## 1. Общая картина

- Beauty-кабинет есть только в `zangar_business` (32 файла, ~3200 строк в `lib/beauty/`).
- `zangar_client` знает о направлениях (`lib/verticals/`), но открывает только `home_services`. Экранов и API-клиента Beauty нет.
- `zangar_pro` и `zangar_control` не содержат кода Beauty.
- Все четыре приложения: `material_ui`, `Navigator` + `MaterialPageRoute` без router-пакета, состояние на `ChangeNotifier`/`InheritedWidget`/`StatefulWidget` без bloc/provider, HTTP через `package:http`, конфиг только из `--dart-define`, `zangar_observability` подключён.
- Бэкенд Beauty отдельный (`services/beauty`), общий Keycloak. Токены приложений принимаются по audience `zangar-api`, Control дополнительно требует `zangar-control-api`.

## 2. По приложениям

### 2.1 Client (`apps/zangar_client`)

- Навигация: `lib/shell/home_shell.dart`, вкладки Главная/Сервисы/Заказы/Профиль; guest mode (`lib/app.dart:153`, `:327`).
- Состояние: контроллеры `ChangeNotifier` и scope-виджеты (`shell/scope.dart`, `booking/scope.dart`, `orders/scope.dart`).
- API: `booking/http_backend.dart` + `booking/booking_transport.dart`, отдельные `*_api.dart` по областям.
- Конфиг: `lib/config.dart` - `ZANGAR_ISSUER`, `ZANGAR_ENV`, `ZANGAR_HOME_SERVICES_URL`. **`ZANGAR_BEAUTY_URL` нет.**
- Auth: `zangar_identity` + `zangar_phone_signin` (нативный 6-значный OTP), client `zangar-client`, саморегистрация разрешена.
- Точки входа Beauty: карточка направления (`verticals/vertical_cards.dart:52` уже различает `beauty`), но `verticals_controller.dart:10` имеет `openable = {home_services}`, а `shell/home_shell.dart:108` возвращает управление для любого другого кода. В HS миграция `V85__verticals.sql:26` заводит beauty выключенным.
- Переиспользуется: guest mode и `ui/route_guard.dart`, выбор города, уведомления, favorites, история заказов, экран прямой оплаты (`payments/direct_payment_*`), отзыв, `zangar_design` (checkout, service, home), `zangar_calendar` (только кнопка "в календарь"), `zangar_maps_launcher`, `zangar_chat` (UI).
- Связанность с HS: модели заказов, оплаты, отзыва и избранного живут в приложении и названы вокруг HS booking/order. Объединённая история требует либо адаптера в общий view-model, либо отдельного списка.

### 2.2 Business (`apps/zangar_business`)

- Навигация: `lib/app.dart` `_signedIn` -> `WorkspaceHost`; модули `homeServices` (OnboardingFlow -> HomeShell) и `beauty` (`beauty/beauty_shell.dart`, 5 вкладок).
- API Beauty: `beauty/beauty_api.dart`, конфиг `lib/config.dart:19` (`ZANGAR_BEAUTY_URL`, пусто = workspace отсутствует).
- Членство: `GET {beauty}/api/v1/partner/me` и `HomeServicesProbe` (`beauty/beauty_workspace.dart`).
- Переиспользует из приложения: `ui/biz_chrome.dart`, `shell/ref_card.dart`, `ui/price_format.dart`, `shell/app_settings.dart`, `AuthorizedSend` из `orders/orders_api.dart`.
- Тесты: `test/beauty_screens_test.dart` (на `test/beauty_fake.dart`), `test/beauty_capture_test.dart` (по флагу shots). Захваты в `docs/evidence/beauty/business/` сделаны на фейке.
- Вызовы API, для которых UI нет, хотя API есть: галерея услуги, фото мастера, логотип, уведомления партнёра.
- Наблюдение по референсам (не формальная проверка соответствия): на Главной нет метрик загрузки и выручки, двух быстрых действий и колокольчика; "Записи" - список вместо сетки день/неделя/месяц; в "Команде" нет специализации и рейтинга; в "Финансах" нет итогов.

### 2.3 Pro (`apps/zangar_pro`)

- Навигация: `shell/pro_shell.dart`; auth `auth/pro_auth.dart`, client `zangar-pro`, только существующие аккаунты с ролью `pro`.
- API: `jobs/jobs_api.dart`, `jobs_transport.dart`, `payment_api.dart`, `location_api.dart`; всё вокруг "jobs" HS.
- Конфиг: только HS URL. Зависимости `zangar_workspaces` нет.
- Точки входа Beauty: отсутствуют. Нужны `WorkspaceHost`, `ZANGAR_BEAUTY_URL`, экран ввода кода приглашения.
- Переиспользуется: `zangar_workspaces` (probe уже считает `not_a_specialist` признаком нечленства), `ui/schedule_*` (после отвязки от моделей), `ui/reviews_screen.dart`, `ui/notifications_screen.dart`, `ui/pro_kit.dart`, `pro_chrome.dart`, `zangar_chat`.
- Не нужно в Beauty: location sharing, маршруты, сметы.

### 2.4 Control (`apps/zangar_control`) и web BFF

- Навигация: `shell/control_shell.dart` (617 строк), разделы `control_section.dart`, `destination_router.dart`; backends через `ControlBackends` (InheritedWidget).
- Auth: mobile - `zangar_identity` (password + TOTP); web - `auth/web_session.dart` -> BFF (cookie + CSRF, ADR-007).
- **BFF однобэкендный**: `bff/src/main/resources/application.properties` `control.backend=${ZANGAR_HOME_SERVICES_URL}`; `ControlGateway.java` пересылает только `/api/v1/control/**`, `/me/security/**`, `/cities` в этот backend. Beauty Control API с теми же путями `/api/v1/control/**` конфликтует по префиксу: нужен отдельный префикс (например `/beauty/api/v1/control/**`) и второй upstream в BFF, плюс `ZANGAR_BEAUTY_URL` в мобильной сборке и на сервисе Render.
- Realtime relay выводится из того же upstream (`RealtimeRelayConfig.java:30-37`), для Beauty его нет.
- Operators: Beauty ведёт собственный реестр операторов и аудит (`/api/v1/control/admins`, `/audit-log`), отдельно от HS. UI `ui/admins/*` можно переиспользовать, но это две независимые матрицы прав; нужно архитектурное решение (один администратор заводится дважды). Без `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` все вызовы Control, кроме `/me`, дают 403 (PROGRESS.md).
- Переиспользуется: `ui/table/*`, `paged_view.dart`, `orders_*`, `reviews_screen.dart`, `ui/admins/audit_view.dart`, `overview_*`.

## 3. Общие пакеты

| Пакет | Что даёт Beauty | Чего не хватает |
|---|---|---|
| `zangar_design` | токены, темы, состояния, checkout, service-компоненты, `notifications_view`, `CityTime`, фото | `CityTime` хранит один глобальный offset (`city_time.dart:10`): два домена и города в разных зонах его перетирают; `Salon.timezone` Business не использует |
| `zangar_identity`, `zangar_phone_signin`, `zangar_app_lock`, `zangar_device` | вход, passkey, биометрия, deep links - готово | маршрутизация ссылки/пуша по домену |
| `zangar_push` | регистрация устройств, настройки; Beauty API той же формы (`api.dart:21`) | `PushService` принимает один `PushApi`; нужна регистрация в двух backend и маршрутизация по `PushMessage.domain` |
| `zangar_realtime` | клиент WS | в Beauty нет realtime backend |
| `zangar_chat` | UI, контроллер, абстрактный `ChatApi` | `HttpChatApi` жёстко ходит в `/booking-requests` и `/pro/jobs`; чата в Beauty API нет |
| `zangar_calendar` | только кнопка "добавить в календарь" | сетки день/неделя/месяц тут нет |
| `zangar_maps_launcher` | навигаторы - готово | - |
| `zangar_workspaces` | переключатель Business (и Pro) | домены заданы enum; кэш/пробы только для двух |
| `zangar_observability` | диагностика во всех приложениях | - |

### Что вынести, чтобы не дублировать

Приложения не могут импортировать друг друга (`architecture_quality.py` - правило boundary), поэтому общее для двух приложений должно жить в `packages/`.

1. `zangar_beauty_api` (модели Appointment/Salon/Service, транспорт, коды ошибок): сейчас всё в `apps/zangar_business/lib/beauty/`; Client, Pro и Control иначе скопируют его. Сделать до начала второго потребителя.
2. Сетка расписания: из `zangar_pro/lib/ui/schedule_*` и `zangar_business/lib/ui/activity_calendar.dart` в пакет (расширить `zangar_calendar`) - для Business 02-04 и Pro 02-04.
3. Общая проверка членства/`AuthorizedSend` (typedef сейчас берётся из `orders/orders_api.dart`).
4. Статусные чипы, страница с пагинацией/состояниями (`beauty_kit.dart` 357 строк) - только если понадобится второму приложению.
5. Client и Control переиспользуют свои экраны внутри приложения; пакет не нужен.

## 4. Связанность с Home Services

- `HomeServicesProbe` и `PartnerAccess` делают HS первым (default) модулем; без ответа HS salon-only пользователь зависит от логики `controller.dart:104-108`.
- Первый вход (и вход после sign-out) ждёт обе пробы (`controller.dart:87`, таймаут 20 с): холодный старт Beauty на Render Free задерживает и пользователей только HS.
- Push, realtime, partner access, onboarding, deep links в Business привязаны к HS.
- Client verticals берутся из HS: доступность Beauty управляется другим сервисом.
- CI: изменение `services/beauty/api/openapi.yaml` запускает Business app и iOS.

## 5. Ограничения quality gates

`scripts/architecture_quality.py` (храповик: нарушение не должно появляться или расти):
- Dart: 500 строк по умолчанию; `*controller`/`*repository` 400; `*widget(s)` 300; `*model(s)` 250; тесты 800.
- Запрещены импорты между приложениями и циклы импортов.
- Опубликованные Flyway-миграции неизменяемы.

Файлы уже выше лимита, то есть расти не могут: `control_shell.dart` 617, `business/shell/profile_screen.dart` 543, `client/shell/catalog_tab.dart` 780, `addresses_screen.dart` 738, `booking/http_backend.dart` 726, `orders/order_sheets.dart` 704, `checkout/checkout_controller.dart` 690.

`scripts/complexity_quality.py`: для изменённых dart-файлов пороги cc 112, weighted 105, longest 221, nesting 3, types 30.

`scripts/hardcode_quality.py` (без baseline): URL только в `config.dart`; slug городов в коде приложений запрещены; секреты и телефоны запрещены.

`scripts/layering_quality.py` - только backend. AGENTS.md: для каждого экрана с референсом обязательны захваты "до/после" и минимум два раунда сравнения; для Beauty это не выполнено.

## 6. CI и передача Beauty URL

| Workflow | Приложение | Beauty URL |
|---|---|---|
| `business-app.yml:105-110` | Business APK | **да** (`.github/dev.env` -> `https://zangar-dev-beauty.onrender.com`, variable перекрывает) |
| `client-app.yml:135` | Client APK | нет |
| `pro-app.yml:122` | Pro APK | нет |
| `control-app.yml:110` (web), `:144` (APK) | Control | нет |
| `ios.yml:46` | матрица приложений | только `vars.BEAUTY_URL`, иначе пусто; `dev.env` не читается |
| `ios-testflight-dev.yml:30` | iOS DEV | то же |
| `android-release.yml`, `ios-testflight-prod.yml` | PROD | нет |

Дополнительно: `business-design.yml` не покрывает Beauty-захваты; `dev-app-login-capture.yml` не имеет Beauty-проверок. `required_ci_workflows.py` выводит обязательность из path-фильтров, поэтому новые пакеты надо добавить в `paths` app-workflow.

## 7. Риски и дефекты

### Высокие

1. **Пропадают новые записи после 200.** `services/beauty/.../AppointmentReadRepository.java:71` (partner) и `:84` (pro): `ORDER BY a.slot_start` по возрастанию + `LIMIT 200`. Business Главная, Записи, Финансы строятся на этом списке (`home_tab.dart`, `bookings_tab.dart`, `finance_tab.dart:36`). Нужны from/to и пагинация.
2. **Круг приглашения мастера.** Роль `pro` выдаётся после accept, а вход в Pro требует роль (`platform/identity/README.md:51`). Backend принимает и consumer-токен, но ни в Client, ни в другом приложении UI ввода кода нет. Business уже выдаёт коды (`invite_card.dart`), принять их из приложений нельзя.
3. **Feature flag закроет кабинет при следующем деплое Beauty.** `PartnerFeatureFlagInterceptor` отвечает `403 feature_disabled` на весь `/partner/**`; feature-flags не развёрнут (NEXT_TASK.md). Probe считает это `unknown` (`membership.dart`, `notMemberCodes`), salon-only владелец увидит экран "недоступно". Развёрнутый сейчас образ, по хронологии записей, собран до gate (не проверялось).
4. **Control web не может достичь Beauty** (раздел 2.4), конфликт префиксов `/api/v1/control/**`.

### Средние

5. Перенос не предлагает время, пересекающееся с переносимой записью того же мастера: `SlotsService.java:81-83` (`excludeAppointmentId=null`), `beauty_api.dart:106-114`. Сам POST reschedule исключение поддерживает (`SlotsService.validateSlot`).
6. Push в Business Beauty не работает: устройство регистрируется только в HS (`main.dart:38`).
7. Тап по пушу/ссылке всегда открывает HS `NotificationsScreen`, даже в workspace Beauty (`app.dart:242-250`, `:174-177`); для salon-only это экран с ошибкой доступа.
8. В Beauty-кабинете нет настроек безопасности (биометрия, passkey) и уведомлений (`more_tab.dart:33-38`).
9. Beauty-экраны не обновляются сами: нет realtime и периодического опроса (у HS опрос 45 с), только pull-to-refresh и перезагрузка после действия.
10. iOS-сборки выйдут без Beauty, если не задана variable `BEAUTY_URL` (`ios.yml:46`, `ios-testflight-dev.yml:30`), а Android - с Beauty: расхождение платформ.
11. Создание салона (`POST /control/partners`) принимает `memberSubject`, но роль `business` в Keycloak Beauty не назначает (умеет только `pro`); владельцу нужна ручная выдача роли.
12. CRM, чат и карточки записей не имеют имени/телефона клиента: нужно решение по приватности.

### Низкие

13. `beauty_kit.dart` `_BeautyLoadState._reload` ловит только `BeautyException`: ошибка разбора JSON в `fromJson` оставит бесконечную загрузку.
14. `design/beauty/*/README.md` разошлись с OpenAPI 0.8.0 (часть "Missing" уже реализована); `docs/production/beauty/PROGRESS.md` упоминает "Missing: notifications" для Business - это по-прежнему так.
15. `scripts/affected_components.py:14` не перечисляет `zangar_workspaces` в `APP_PACKAGES`: изменение пакета выбирает все компоненты (консервативно, но дорого по CI).

## 8. Рекомендуемый порядок

1. Бэкенд: диапазон дат/пагинация (D1), исключение записи в slots, порядок деплоя feature-flags -> Beauty.
2. Identity/приглашение: решить, где принимается код (Client или изменение gate Pro).
3. Пакет `zangar_beauty_api`, затем параллельно: Client booking-поток; Pro workspace + записи; Control BFF second upstream.
4. Push/уведомления по доменам.
5. Визуальная проверка по AGENTS.md для каждого экрана до повышения статуса.
