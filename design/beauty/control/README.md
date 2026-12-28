# ZANGAR Control: Beauty visual references

Concept references built on the existing Control design (`packages/zangar_design` tokens, violet sidebar, phone app
bar and bottom navigation from `control_shell.dart`). The owner gave no Beauty reference for Control; these follow
the existing design system. Russian only. All names, numbers, addresses and ids are fictional. No photos: gradient
blocks stand for media.

## Files

- `png/desktop/<id>-light|dark.png`: 1440x900.
- `png/phone/<id>-light|dark.png`: 390x844 at scale 2 (first viewport; content below the fold scrolls).
- Source: `index.html?screen=<id>&theme=light|dark`, `screens.js`, `control.css`, `tokens.css`. Fonts are loaded
  from `packages/zangar_design/fonts`. Re-render: `node render.js`.

## Screens (33, 132 PNG)

Paths in the last column are under `/api/v1` of the Beauty service.

| id | Screen | State | Backend |
|---|---|---|---|
| `dashboard-all` | Главная: все направления | Сводная аналитика, фильтр Все | нет сводного эндпоинта Beauty (analytics) |
| `dashboard-home` | Главная: Home Services | Фильтр Home Services | Home Services: существующие эндпоинты Control |
| `dashboard-beauty` | Главная: Beauty | Фильтр Beauty | analytics |
| `salons` | Реестр салонов | Реестр салонов | GET /control/partners (без пагинации, фильтров, рейтинга, счётчиков) |
| `salon-detail` | Карточка салона | Карточка салона | partner detail/update, stats, schedule |
| `salon-create` | Подключение салона | Подключение салона | POST /control/partners (есть) |
| `salon-branches` | Филиалы салона | Филиалы | branches |
| `specialists` | Модерация специалистов | Очередь мастеров | specialists list/moderation |
| `specialist-detail` | Проверка специалиста | Проверка мастера | specialist detail/moderation |
| `portfolio` | Модерация портфолио | Модерация фото | media moderation |
| `services` | Модерация услуг | Услуги салонов | services list/moderation |
| `categories` | Категории Beauty | Категории | categories CRUD (есть только чтение активных) |
| `category-edit` | Редактирование категории | Форма категории | categories CRUD |
| `appointments` | Реестр записей | Активные записи | GET /control/appointments?partnerId&status (есть; без пагинации, поиска, периода) |
| `appointments-history` | История записей | История записей | то же; пагинация и период отсутствуют |
| `appointment-detail` | Запись: детали и история | Детали и история | GET /control/appointments/{id} (есть); события и история оплаты отсутствуют |
| `reviews` | Модерация отзывов | Модерация отзывов | GET /control/reviews, PUT .../publication (есть) |
| `complaints` | Жалобы и споры | Жалобы и споры | complaints/disputes |
| `dispute-detail` | Разбор спора | Разбор спора | disputes detail/decision |
| `restrictions` | Ограничения | Ограничения | restrictions |
| `restriction-new` | Новое ограничение (диалог) | Диалог ограничения | restrictions |
| `audit` | Журнал администраторов | Журнал действий | audit log |
| `domains` | Направления: активация | Активация направлений | business domains |
| `domain-cities` | Направления: города | Города направлений | domain cities |
| `domain-companies` | Подключение компаний к направлениям | Подключение компаний | domain company connection |
| `domain-flags` | Feature flags | Feature flags | feature flags |
| `domain-rules` | Комиссия и правила отмены | Комиссия 0% и отмены | commission/cancellation settings |
| `domain-notifications` | Настройки уведомлений | Настройки уведомлений | notification settings |
| `state-loading` | Состояние: загрузка | Загрузка | - |
| `state-empty` | Состояние: пусто | Пусто | - |
| `state-error` | Состояние: ошибка | Ошибка | - |
| `state-offline` | Состояние: нет сети | Нет сети | - |
| `state-partial` | Состояние: одно направление недоступно | Beauty недоступен, Home Services работает | - |

## Behaviour

- The domain filter (All / Home Services / Beauty) sits in the desktop header and under the phone app bar.
  Domain settings screens have no filter.
- One new sidebar item, "Направления". Other Beauty content lives in existing sections; "Заказы" is labelled
  "Заказы и записи".
- Consumer identity is never shown: Beauty Control views do not include it (restrictions use a client code).
- A failing Beauty service must not break Home Services (`state-partial`).

## Deviations and open points

- Policy values (cancellation windows, no-show limit, notification matrix, flag names, restriction measures) are
  placeholders for the layout, not approved rules.
- Money is direct payment between client and salon; Control moves no money.
- The phone bottom item "Заказы" is shown as "Записи" in every filter here; the app should follow the filter.

## Backend

Existing: `GET/POST /control/partners`, `GET /control/appointments[/{id}]`, `GET /control/reviews`,
`PUT /control/reviews/{id}/publication`, `GET /catalog/categories`.

Missing: see `BACKEND_GAPS` below. Nothing here is implemented by these files.

### BACKEND_GAPS

1. Operator permissions (ADR-016) and audit of writes; audit log read and export.
2. Analytics per domain and combined (totals, series, statuses, categories, cities, attention counts).
3. Partner detail, update, activate/deactivate, stats, schedule read; registry pagination, search, filters; export.
4. Branches (list, detail, disable).
5. Specialists: list, detail, moderation decision, restriction.
6. Media (portfolio, specialist, logo) moderation queue and decision.
7. Services list and moderation.
8. Categories: create, update, deactivate, list including inactive, service counts.
9. Appointments: pagination, search, date range, export, event and payment history.
10. Review rejection with reason (publication toggle only today); pagination.
11. Complaints and disputes: list, detail, messages, decision.
12. Restrictions: list, create, lift (salon, specialist, client).
13. Domain settings: activation, cities, company connection, feature flags, commission (read), cancellation rules,
    notification settings.
