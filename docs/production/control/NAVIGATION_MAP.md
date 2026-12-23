# Control — карта навигации и политика «Назад»

Обновлено 2026-12-21 (аудит кода `apps/zangar_control` на main b5223ca + эта ветка). Обязательный критерий каждого экрана: навигация проверена (см. SCREEN_ACCEPTANCE_CRITERIA.md п. 11).

## Архитектура
- `ControlApp` (`lib/app.dart`) выбирает по фазе авторизации: Splash → `SignInScreen` → `ControlShell`. Это один root `Navigator` (MaterialApp), без именованных маршрутов и без go_router.
- `ControlShell` (`lib/shell/control_shell.dart`): 13 секций (`_Section`), переключаются состоянием (`_select`), а не маршрутами. Wide (≥960 dp): sidebar + шапка, тело секции в собственном вложенном `Navigator` (`_NestedBody`), поэтому детали (заказ, спор, заявка, форма) открываются внутри области контента. Compact: AppBar + `NavigationBar` (4 основных) + `Drawer` («Ещё»); детали уходят в root Navigator.
- Диалоги/листы: `showDialog` / `showModalBottomSheet` на root Navigator — закрываются фреймворком до политики shell.

## Найденная проблема (исправлена)
В wide-layout системная «Назад» (Android) передавалась root Navigator, у которого один маршрут — вложенный Navigator секции её не получал, и приложение закрывалось на вложенных экранах. В compact «Назад» с любой секции, кроме Главной, тоже закрывала приложение.

## Политика «Назад» (централизовано, `ControlShell._onBack`)
1. Открыт drawer → закрыть drawer.
2. У секции есть вложенные экраны → `maybePop()` (уважает `PopScope` форм с несохранёнными изменениями: reviews, performance, specialist_history).
3. Секция ≠ Главная → перейти на Главную (стек секций плоский, циклов нет).
4. Главная → выход из приложения (Android: `SystemNavigator.pop`; iOS жеста «Назад» на корне нет; web — управляется браузером).
Вложенные Navigator-ы теперь имеют отдельный `GlobalKey` на секцию (общий ключ переносил бы state между секциями).

## Тесты
`test/navigation_back_test.dart` (Android variant): wide — Back из детали возвращает к списку без выхода; wide — Back из корня секции → Главная, выход только с Главной; compact — Back из детали; compact — Back закрывает drawer, затем выход только с Главной. Регресс: `test/shell_test.dart` (wide: деталь сохраняет sidebar и шапку).

## Аудит остальных пунктов (факт, без приукрашивания)
| Пункт | Состояние | Действие |
|---|---|---|
| Back Android / жест | исправлено, покрыто тестами | — |
| In-app «Назад» | есть в деталях (`geo-back`, формы) | проверять на каждом экране |
| iOS swipe-back | `MaterialPageRoute` на iOS даёт жест; `ios/` проекта нет (NEXT_TASK, native plan) | проверка на устройстве невозможна |
| Сохранение состояния/фильтров/скролла при смене секции | сделано (PR #824): `SectionStack` держит посещённые секции живыми, секция старше 2 мин пересоздаётся | — |
| Bottom Nav / Sidebar | работают, активный пункт подсвечен; повторный тап по активной секции не сбрасывает стек | уточнить поведение при реализации B2 |
| Push-уведомления / deep links | сделано: `ControlDestination` (`lib/shell/control_destination.dart`) разбирает payload push и ссылки `/control/{orders,disputes,applications,support}/<id>`; `DestinationRouter` (`destination_router.dart`) грузит цель с сервера заново (RBAC сервера), неизвестное/недоступное -> остаёмся на месте, id валидируются (`[A-Za-z0-9_-]{1,64}`), дубль верхнего экрана не стекается. Приём URL от ОС подключён в коде (см. раздел «Hardening» ниже); нативная привязка домена — owner-gated (B-NAV1) | подключить ОС-ссылки вместе с native/web-планом |
| Возврат к первоначальному действию после входа | сделано: `PendingDestination` в `ControlApp` хранит kind+id в памяти пока нет сессии (в т.ч. при истечении) и открывает цель один раз после входа; на диск не пишется. Не покрывает: возврат на секцию без детали (только детали из push/ссылок) | — |
| Закрытие диалогов/листов | стандартно (root navigator); тест: Back закрывает диалог и не уходит из секции/приложения | проверять на каждом экране |
| Предупреждение о несохранённых изменениях | сделано: `UnsavedChangesGuard` (`lib/shell/unsaved_guard.dart`, диалог RU/KK/EN) автоопределяет изменения текстовых полей/переключателей; применён в `pushFormPage` (категории, баннеры, каталог) и форме города (география); системный Back и стрелка «назад» формы. Прежние `PopScope` reviews/performance/specialist_history не менялись; `_SpecialistDialog` и прочие экраны без текстовых форм не охвачены | — |
| Дубли экранов / циклы | покрыто тестом `navigation_destination_test.dart` для цели push/ссылки (одинаковый заказ не открывается дважды подряд). Ручное открытие того же заказа из других деталей этим не защищено | — |

## Hardening навигации (2026-12-23, ветка claude/control-navigation-hardening)
Карта фактического поведения и покрытия. Тесты: `test/navigation_hardening_test.dart` (новый), `test/navigation_back_test.dart`, `test/navigation_destination_test.dart`, `test/section_stack_test.dart`, `test/shell_test.dart`.

| Сценарий | Реализация | Тест |
|---|---|---|
| Root + системный Back: выход только с Главной (Android); на iOS Back на корне не выходит | `handleSectionBack` (`shell/section_back.dart`) | `navigation_back_test` (wide/compact), `hardening`: «iOS: Back at the root never exits» |
| Вложенный экран -> Back возвращает на предыдущий, вторая Back — на Главную, выход только после | вложенный Navigator секции + `maybePop` | `navigation_back_test`; `hardening`: «Back from a nested screen ... two Backs» |
| iOS swipe-back в секции (wide) | `MaterialPageRoute` во вложенном Navigator | `hardening`: «iOS: edge swipe returns from a detail» (compact: детали идут в root Navigator, жест тот же) |
| Смена раздела сохраняет стек/фильтры | `SectionStack` | `hardening`: wide — открытая деталь спора переживает уход на Главную; compact — введённый поиск каталога; `section_stack_test` (срок 2 мин) |
| Диалог/шит: Back закрывает только его | root Navigator | `navigation_destination_test`; `hardening`: диалог над деталью (первый Back — диалог, второй — деталь) |
| Предупреждение о несохранённом | `UnsavedChangesGuard` (`discardResult`: `false` для страниц-форм, `null` для диалогов). Охвачено: `pushFormPage`, форма города, диалоги `showReasonDialog` / `showRoleDialog` (блок клиента, операторы), диалог привязки специалиста (`_LinkDialog`), форма создания партнёра/специалиста из «Бизнес» | `navigation_destination_test` (страницы); `hardening`: Back/барьер с введённым текстом, Stay/Discard, смена роли, нетронутый диалог не спрашивает, подтверждение не спрашивает, грязный диалог над shell не выводит из секции |
| OS-ссылки | `ControlApp.didPushRouteInformation` -> `ControlDestination.fromLink` (https `/control/...`, `zangar-control://open/control/...`, голый путь; http, OIDC-callback и чужие схемы игнорируются, всегда «обработано», чтобы фреймворк не делал `pushNamed` неизвестного маршрута) -> `openDestination` (тот же серверный резолв, что у push) | `hardening`: парсер, открытие заказа, повтор, неизвестная/недоступная цель и callback, ссылка при выходе из сессии -> открывается один раз после входа |
| Дедупликация одного destination | `DestinationTracker` (`shell/destination_tracker.dart`, `NavigatorObserver` root Navigator): уже открытый `dest:*` не пушится второй раз, экраны выше него закрываются через `maybePop` (guard несохранённого уважается, цикла нет) | `hardening`: повтор того же заказа; заказ под спором -> спор закрыт, заказ наверху, стек короче; guard не обходится |
| Возврат к действию после входа | `PendingDestination` | `hardening` + `navigation_destination_test` |

Оставшиеся ограничения (факт):
- Нативная привязка App Links / Universal Links не сделана — owner-gated, `BLOCKERS.md` B-NAV1 (нет домена, нет `ios/`); `AndroidManifest.xml` не менялся намеренно.
- Дедупликация действует для destination из push/ссылок (`dest:*`). Ручное открытие того же заказа/клиента/специалиста из другого экрана создаёт обычный маршрут без имени: чтобы включить дедупликацию, экран при `Navigator.push` должен передавать `RouteSettings(name: DestinationRouter.keyOf(...))` (правка в файлах orders/specialists/clients — вне этой ветки).
- Inline-формы ответов/решений в экранах споров, поддержки, отзывов не обёрнуты в `UnsavedChangesGuard` (файлы `ui/disputes*`, `ui/support*`, `ui/reviews*` ведут другие ветки); `PopScope` reviews/performance/specialist_history без изменений.
- Проверка iOS swipe-back на устройстве невозможна (нет `ios/`); покрыто только widget-тестом с `TargetPlatform.iOS`.

