# ZANGAR Pro — Beauty visual references

Concept references (2026-12-28) for the beauty specialist, built on the existing Pro design system (`apps/zangar_pro`, `packages/zangar_design`,
`design/home-services/pro`). They are targets for implementation, not captures of a running app. All data is fictional; phones are masked; no photos of people.

- Files: `png/<screen>--<state>--<light|dark>.png`, 390x844 logical at 2x.
- Sources: `src/` (open `src/index.html`; re-render with `NODE_PATH=$(npm root -g) node src/render.js`). Fonts are loaded from `packages/zangar_design/fonts`.
- Navigation: Главная, Записи, Доход, Профиль. No courier, route or estimate features.
- Sheets, dialogs and lifecycle variants have no own loading/error states (the parent screen's apply). Forms have no empty state.
- Client identity is not shown ("Клиент салона"): Pro must not see consumer identity unless a privacy decision changes that.
- Income means the specialist's reward calculated by salon rules; no such rules or endpoint exist.
- Implementation rule: where a backend item is in "Missing", show an honest absence until it exists; never fake data or a dead control.
- Endpoint paths are relative to `/api/v1` of `services/beauty`. "Exists" is from code/OpenAPI reading; Beauty is not deployed.

## Screens

<!-- generated:start -->

27 screens, 200 PNG files.

| Screen (file prefix) | Screen | States | Exists today | Missing |
|---|---|---|---|---|
| `01-today` | Сегодня (главная) | default, loading, empty, error, offline | `GET /pro/me`, `GET /pro/appointments`, `PUT /pro/availability`, `POST /pro/appointments/{id}/accept` | `room/resource of the visit` |
| `02-calendar-day` | Календарь: день | default, loading, empty, error, offline | `GET /pro/appointments` | `GET /pro/appointments?from&to (today: full list, max 200)`, `GET /pro/schedule (breaks, time off)` |
| `03-calendar-week` | Календарь: неделя | default, loading, empty, error, offline | `GET /pro/appointments` | `GET /pro/appointments?from&to (today: full list, max 200)` |
| `04-calendar-month` | Календарь: месяц | default, loading, empty, error, offline | `GET /pro/appointments` | `GET /pro/appointments?from&to (today: full list, max 200)` |
| `05-detail-assigned` | Запись: подтверждение мастером | default, loading, empty, error, offline | `GET /pro/appointments/{id}`, `POST /pro/appointments/{id}/accept`, `POST /pro/appointments/{id}/decline` | — |
| `06-detail-accepted` | Запись: принята, ждём клиента — состояния как у 05 | default | `GET /pro/appointments/{id}`, `POST /pro/appointments/{id}/start` | `client arrived (CHECKED_IN)`, `late mark`, `pro cancel/reschedule request`, `chat (conversations, messages, realtime)` |
| `07-detail-arrived` | Запись: клиент пришёл — состояния как у 05 | default | `POST /pro/appointments/{id}/start` | `client arrived (CHECKED_IN)` |
| `08-detail-in-progress` | Запись: услуга идёт — состояния как у 05 | default | `POST /pro/appointments/{id}/complete` | `add-on proposal and client approval`, `chat (conversations, messages, realtime)` |
| `09-addon-approval` | Дополнение: ожидает согласия клиента | default, loading, empty, error, offline | — | `add-on proposal and client approval`, `service add-ons CRUD` |
| `10-detail-completed` | Запись: завершена — состояния как у 05 | default | `GET /pro/appointments/{id}` | — |
| `11-late` | Клиент опаздывает (лист) | default | — | `late mark` |
| `12-no-show` | Клиент не пришёл (подтверждение) | default | — | `POST /pro/appointments/{id}/no-show` |
| `13-cancel-reschedule` | Запрос переноса или отмены | default, loading, error, offline | — | `pro cancel/reschedule request` |
| `14-complete-confirm` | Завершение услуги (подтверждение) | default | `POST /pro/appointments/{id}/complete` | — |
| `15-chats` | Чаты | default, loading, empty, error, offline | — | `chat (conversations, messages, realtime)` |
| `16-chat` | Чат по записи | default, loading, empty, error, offline | — | `chat (conversations, messages, realtime)` |
| `17-income` | Доход | default, loading, empty, error, offline | — | `GET /pro/income?from&to (needs salon payout rules)` |
| `18-income-period` | Доход: выбор периода (лист) | default | — | `GET /pro/income?from&to (needs salon payout rules)` |
| `19-profile` | Профиль | default, loading, empty, error, offline | `GET /pro/me`, `PUT /pro/availability` | `PUT /pro/me (profile edit)`, `specialist specialization field`, `rating summary for specialist` |
| `20-profile-edit` | Редактирование профиля | default, loading, error, offline | `GET /pro/me` | `PUT /pro/me (profile edit)`, `pro photo upload` |
| `21-portfolio` | Портфолио | default, loading, empty, error, offline | — | `pro portfolio CRUD and moderation` |
| `22-services` | Мои услуги | default, loading, empty, error, offline | — | `GET /pro/services`, `service–specialist assignment and individual price/duration` |
| `23-schedule` | Мой график | default, loading, empty, error, offline | — | `GET /pro/schedule (breaks, time off)`, `time-off request by specialist` |
| `24-reviews` | Отзывы | default, loading, empty, error, offline | `GET /pro/reviews` | `rating summary for specialist` |
| `25-notifications` | Уведомления | default, loading, empty, error, offline | `GET /pro/notifications`, `POST /pro/notifications/read`, `PUT /notifications/devices`, `GET/PUT /notifications/preferences` | `review notification` |
| `26-invite` | Приглашение салона | default, loading, empty, error, offline | `GET /pro/me (after linking)` | `specialist invite and account linking` |
| `27-workspace` | Переключатель направлений (лист) — показывается только при доступе к нескольким направлениям | default, loading, error, offline | `GET /pro/me (Beauty)`, `GET /pro/me (Home Services)` | — |

## Missing backend (deduplicated)

- `GET /pro/appointments?from&to (today: full list, max 200)`
- `GET /pro/income?from&to (needs salon payout rules)`
- `GET /pro/schedule (breaks, time off)`
- `GET /pro/services`
- `POST /pro/appointments/{id}/no-show`
- `PUT /pro/me (profile edit)`
- `add-on proposal and client approval`
- `chat (conversations, messages, realtime)`
- `client arrived (CHECKED_IN)`
- `late mark`
- `pro cancel/reschedule request`
- `pro photo upload`
- `pro portfolio CRUD and moderation`
- `rating summary for specialist`
- `review notification`
- `room/resource of the visit`
- `service add-ons CRUD`
- `service–specialist assignment and individual price/duration`
- `specialist invite and account linking`
- `specialist specialization field`
- `time-off request by specialist`

<!-- generated:end -->
