# ZANGAR Business — Beauty visual references

Concept references (2026-12-28) for the salon CRM, built on the existing Business design system (`apps/zangar_business`, `packages/zangar_design`,
`design/home-services/business`). They are targets for implementation, not captures of a running app. All data is fictional; phones are masked; no photos of people.

- Files: `png/<screen>--<state>--<light|dark>.png`, 390x844 logical at 2x.
- Sources: `src/` (open `src/index.html`; re-render with `NODE_PATH=$(npm root -g) node src/render.js`). Fonts are loaded from `packages/zangar_design/fonts`.
- Navigation: Главная, Записи, Команда, Финансы, Ещё.
- Sheets and dialogs have no own loading/error states (the parent screen's apply). Forms have no empty state.
- Implementation rule: where a backend item is in "Missing", show an honest absence until it exists; never fake data or a dead control.
- Endpoint paths are relative to `/api/v1` of `services/beauty`. "Exists" is from code/OpenAPI reading; Beauty is not deployed.
- Open decision: Beauty appointment views carry no client identity, while the CRM and chat screens need a name and phone. This needs a privacy decision before implementation.

## Screens

<!-- generated:start -->

41 screens, 340 PNG files.

| Screen (file prefix) | Screen | States | Exists today | Missing |
|---|---|---|---|---|
| `01-dashboard` | Главная (дашборд) | default, loading, empty, error, offline | `GET /partner/me`, `GET /partner/appointments`, `GET /partner/notifications` | `GET /partner/analytics/summary (load, revenue)`, `client name/contact in partner appointment views (privacy decision needed)` |
| `02-calendar-day` | Календарь: день, все мастера | default, loading, empty, error, offline | `GET /partner/appointments`, `GET /partner/specialists`, `GET /partner/specialists/{id}/time-off` | `GET /partner/appointments?from&to&specialistId (today: status filter only, max 200)`, `client name/contact in partner appointment views (privacy decision needed)`, `GET/PUT /partner/specialists/{id}/schedule (hours and breaks)` |
| `03-calendar-week` | Календарь: неделя | default, loading, empty, error, offline | `GET /partner/appointments` | `GET /partner/appointments?from&to&specialistId (today: status filter only, max 200)`, `client name/contact in partner appointment views (privacy decision needed)` |
| `04-calendar-month` | Календарь: месяц | default, loading, empty, error, offline | `GET /partner/appointments` | `GET /partner/appointments?from&to&specialistId (today: status filter only, max 200)` |
| `05-calendar-filters` | Фильтры календаря (лист) | default | `GET /partner/appointments?status`, `GET /partner/specialists`, `GET /partner/services` | `GET /partner/appointments?from&to&specialistId (today: status filter only, max 200)` |
| `06-appointment-pending` | Запись: ожидает подтверждения | default, loading, empty, error, offline | `GET /partner/appointments/{id}`, `POST /partner/appointments/{id}/confirm`, `POST /partner/appointments/{id}/decline` | `client name/contact in partner appointment views (privacy decision needed)` |
| `07-appointment-assigned` | Запись: назначена, действия — состояния как у 06 | default | `GET /partner/appointments/{id}`, `POST /partner/appointments/{id}/start`, `POST /partner/appointments/{id}/reschedule`, `POST /partner/appointments/{id}/assign`, `POST /partner/appointments/{id}/no-show`, `POST /partner/appointments/{id}/cancel` | `appointment event history in partner API`, `client name/contact in partner appointment views (privacy decision needed)` |
| `08-appointment-payment` | Запись: завершена, прямая оплата — состояния как у 06 | default | `GET /partner/appointments/{id}`, `GET /partner/appointments/{id}/payment`, `POST /partner/appointments/{id}/payment/confirm`, `POST /partner/appointments/{id}/payment/reject` | `final price above the booked one for "from" services`, `client name/contact in partner appointment views (privacy decision needed)` |
| `09-assign-specialist` | Назначить мастера (лист) | default | `GET /partner/specialists`, `POST /partner/appointments/{id}/assign` | `specialist availability for a given interval in partner API`, `service–specialist assignment and individual price/duration` |
| `10-cancel-confirm` | Отмена записи (подтверждение) | default | `POST /partner/appointments/{id}/cancel` | — |
| `11-create-services` | Новая запись: услуги (шаг 1) | default, loading, error, offline | `GET /partner/services`, `GET /partner/specialists` | `POST /partner/appointments (admin booking)` |
| `12-create-time` | Новая запись: время и клиент (шаг 2) | default, loading, error, offline | `GET /catalog/services/{id}/slots` | `POST /partner/appointments (admin booking)`, `walk-in client record` |
| `13-reschedule` | Перенос записи | default, loading, error, offline | `GET /catalog/services/{id}/slots`, `POST /partner/appointments/{id}/reschedule` | `client name/contact in partner appointment views (privacy decision needed)` |
| `14-block-time` | Заблокировать время | default, loading, error, offline | `POST /partner/specialists/{id}/time-off` | `time-off conflict check with existing bookings` |
| `15-breaks` | Перерывы мастера | default, loading, empty, error, offline | `GET /partner/specialists` | `GET/PUT /partner/specialists/{id}/schedule (hours and breaks)` |
| `16-time-off` | Отсутствия (отпуск, больничный) | default, loading, empty, error, offline | `GET /partner/specialists/{id}/time-off`, `POST /partner/specialists/{id}/time-off`, `DELETE /partner/specialists/{id}/time-off/{timeOffId}` | — |
| `17-services` | Услуги | default, loading, empty, error, offline | `GET /partner/services`, `POST /partner/services` | — |
| `18-service-editor` | Редактор услуги | default, loading, error, offline | `PUT /partner/services/{id}`, `GET /catalog/categories`, `GET /partner/services/{id}/gallery` | `GET /partner/services/{id} (edit form needs kk/en texts and category)`, `service add-ons CRUD`, `service–specialist assignment and individual price/duration` |
| `19-service-photos` | Фото услуги | default, loading, empty, error, offline | `GET /partner/services/{id}/gallery`, `POST /partner/services/{id}/gallery`, `POST /partner/services/{id}/gallery/confirm`, `DELETE /partner/services/{id}/gallery/{imageId}` | — |
| `20-addons` | Дополнения к услуге | default, loading, empty, error, offline | — | `service add-ons CRUD` |
| `21-service-specialists` | Мастера услуги и индивидуальные цены | default, loading, empty, error, offline | `GET /partner/specialists` | `service–specialist assignment and individual price/duration` |
| `22-specialists` | Команда | default, loading, empty, error, offline | `GET /partner/specialists` | `specialist invite and account linking`, `specialist specialization field`, `specialist rating in partner list` |
| `23-invite` | Приглашение мастера | default, loading, error, offline | `POST /partner/specialists (name only)` | `specialist invite and account linking`, `specialist specialization field`, `service–specialist assignment and individual price/duration` |
| `24-specialist-profile` | Профиль мастера | default, loading, empty, error, offline | `PUT /partner/specialists/{id}/availability`, `POST /partner/specialists/{id}/photo`, `POST /partner/specialists/{id}/photo/confirm`, `GET /partner/reviews` | `GET/PUT /partner/specialists/{id} (edit, deactivate)`, `GET /partner/analytics/summary (load, revenue)` |
| `25-specialist-schedule` | График мастера | default, loading, empty, error, offline | `GET /partner/schedule` | `GET/PUT /partner/specialists/{id}/schedule (hours and breaks)` |
| `26-more` | Ещё (меню) | default, loading, error, offline | `GET /partner/me` | `unread chat counter` |
| `27-salon-profile` | Профиль салона | default, loading, error, offline | `GET /partner/me`, `POST /partner/logo`, `POST /partner/logo/confirm` | `PUT /partner/me (salon profile edit, description, phone)` |
| `28-branches` | Филиалы | default, loading, empty, error, offline | `GET /partner/me (single address)` | `branches CRUD` |
| `29-hours` | Часы работы салона | default, loading, error, offline | `GET /partner/schedule`, `PUT /partner/schedule` | `holiday/special-date hours` |
| `30-rooms` | Кабинеты и оборудование | default, loading, empty, error, offline | — | `rooms and equipment CRUD and capacity` |
| `31-booking-rules` | Правила записи и отмены | default, loading, error, offline | — | `booking and cancellation rules GET/PUT` |
| `32-clients` | Клиенты (CRM) | default, loading, empty, error, offline | — | `GET /partner/clients (CRM list, segments, search)`, `client name/contact in partner appointment views (privacy decision needed)` |
| `33-client-card` | Карточка клиента | default, loading, empty, error, offline | — | `GET /partner/clients/{id} (history, totals)`, `client notes`, `chat (conversations, messages, realtime)`, `client name/contact in partner appointment views (privacy decision needed)` |
| `34-finance` | Финансы | default, loading, empty, error, offline | `GET /partner/appointments (paymentStatus per row)`, `GET /partner/appointments/{id}/payment` | `GET /partner/finance/summary?from&to`, `GET /partner/finance/payments?from&to` |
| `35-analytics` | Аналитика | default, loading, empty, error, offline | — | `GET /partner/analytics/summary (load, revenue)`, `GET /partner/analytics/specialists` |
| `36-period` | Выбор периода (лист) | default | — | `GET /partner/finance/summary?from&to` |
| `37-reviews` | Отзывы | default, loading, empty, error, offline | `GET /partner/reviews?published`, `GET /partner/appointments/{id}/review` | `rating summary for partner` |
| `38-notifications` | Уведомления | default, loading, empty, error, offline | `GET /partner/notifications`, `POST /partner/notifications/read`, `PUT /notifications/devices`, `GET/PUT /notifications/preferences` | — |
| `39-chats` | Чаты | default, loading, empty, error, offline | — | `chat (conversations, messages, realtime)` |
| `40-chat` | Чат по записи | default, loading, empty, error, offline | — | `chat (conversations, messages, realtime)` |
| `41-workspace` | Переключатель направлений (лист) — показывается только при доступе к нескольким направлениям | default, loading, error, offline | `GET /partner/me (Beauty)`, `GET /partner/me (Home Services)` | — |

## Missing backend (deduplicated)

- `GET /partner/analytics/specialists`
- `GET /partner/analytics/summary (load, revenue)`
- `GET /partner/appointments?from&to&specialistId (today: status filter only, max 200)`
- `GET /partner/clients (CRM list, segments, search)`
- `GET /partner/clients/{id} (history, totals)`
- `GET /partner/finance/payments?from&to`
- `GET /partner/finance/summary?from&to`
- `GET /partner/services/{id} (edit form needs kk/en texts and category)`
- `GET/PUT /partner/specialists/{id} (edit, deactivate)`
- `GET/PUT /partner/specialists/{id}/schedule (hours and breaks)`
- `POST /partner/appointments (admin booking)`
- `PUT /partner/me (salon profile edit, description, phone)`
- `appointment event history in partner API`
- `booking and cancellation rules GET/PUT`
- `branches CRUD`
- `chat (conversations, messages, realtime)`
- `client name/contact in partner appointment views (privacy decision needed)`
- `client notes`
- `final price above the booked one for "from" services`
- `holiday/special-date hours`
- `rating summary for partner`
- `rooms and equipment CRUD and capacity`
- `service add-ons CRUD`
- `service–specialist assignment and individual price/duration`
- `specialist availability for a given interval in partner API`
- `specialist invite and account linking`
- `specialist rating in partner list`
- `specialist specialization field`
- `time-off conflict check with existing bookings`
- `unread chat counter`
- `walk-in client record`

<!-- generated:end -->
