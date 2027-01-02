# ZANGAR Business: V3 UX research and audit (2026-12-30)

Scope: `apps/zangar_business` (Home Services, «HS», and Beauty, «BE»), Design V2 audit (`../design-v2/business.md`),
existing captures, `services/{home-services,beauty}/api/openapi.yaml`. Read-only; no new renders, no device or user
testing. Tap counts are counted from code and captures (typing and system dialogs excluded).

Evidence paths: `HS/` = `docs/evidence/home-services/business-v2/`, `BE/` = `docs/evidence/beauty/business/`.

## 1. Users and jobs

| Who | Daily job | Frequency |
|---|---|---|
| Dispatcher / administrator | Decide on new requests (30-minute server deadline in HS), assign a master, move or cancel | many per day |
| Owner | See what is at risk, today's load, money received | several glances a day |
| Administrator (BE) | Read the day by master, add a walk-in or phone booking, block time | constant |
| Owner / administrator | Team, hours, services, reviews, disputes | weekly or rarer |

## 2. Main tasks today

| Task | Path | Taps | Screens |
|---|---|---|---|
| HS accept + assign, from Today card | card, Подтвердить, sheet, «Назначить», picker «Назначить» | 5 | order, sheet, accepted, picker |
| HS accept + assign, from queue card | Заказы tab, Подтвердить, Назначить, picker | 4 | queue, picker |
| HS accept + assign, via opened order | tab, card, Принять, Назначить, picker | 5 | queue, incoming, queue, picker |
| HS reschedule | order, Перенести, date, time, submit | 6 | order, reschedule, pickers |
| BE confirm (master preset) | card, Подтвердить | 2 | booking |
| BE confirm with chosen master | card, Назначить мастера, master, Назначить | 4 | booking, sheet |
| BE walk-in | Календарь, Добавить запись, service, time, name, Сохранить | 6 + typing | calendar, form |
| Money for the month | Профиль, Финансы, period | 3 | profile, finance |
| Set company hours | Команда, ..., График (or Календарь, scroll, button) | 3 | |

## 3. Problems (by severity)

### Blocker for the dispatcher job
1. **One decision, three behaviours.** Accept from an order shows a confirm sheet and a success screen; accept on the
   queue card calls the API at once; accept on the incoming screen calls it at once and pops back. Today opens
   `OrderScreen` for a pending order while the queue and calendar open `IncomingOrderScreen`
   (`overview_screen.dart` `_openOrder`, `order_navigation.dart`, `queue_screen.dart` `_decide`,
   `order_screen.dart` `_confirm`; `HS/order_incoming.png`, `HS/order_detail.png`).
2. **The 30-minute deadline is invisible on Today.** `decisionDeadline` is shown on the queue and incoming screens;
   the Today order tile has only a «Ожидает решения» pill (`HS/dashboard--light.png`). A request can auto-decline
   while the owner looks at the home screen.

### Major
3. **Today is not operational.** Hero card and four metric tiles fill the screen; the first actionable order starts
   at the bottom edge, under the navigation (`HS/dashboard--light.png`, `BE/home--light.png`). The HS hero says only
   "ZANGAR Business, 2 active". Revenue "0 ₸" is the first tile. A second summary screen («Подробнее») and four
   stacked quick-action buttons repeat navigation.
4. **HS calendar is a list, not a schedule.** Week strip plus full order cards; no time axis, no master lanes, no
   unassigned lane, no free gaps or overlaps (`HS/calendar--light.png`). Staffing decisions cannot be made there.
5. **BE day grid is read-only and narrow.** Empty slots do nothing (`day_grid.dart`: only blocks have `onTap`), so
   booking from a free slot is impossible; time-off and non-working hours are not visibly distinct; three columns
   fill a 390 px width (`BE/calendar-masters--light.png`).
6. **Order cards are too tall and noisy.** About 2 per screen; a full «Открыть на карте» button on every card and
   two large decision buttons; filter chips run off screen (`HS/orders--light.png`).
7. **Profile is a junk drawer.** Services, finance, reviews, disputes, notifications, help, theme and language sit
   together; two different "company profile" compositions exist (`HS/profile--light.png`, `HS/company_hub.png`);
   BE has its own menu (`BE/more--light.png`). Money and disputes are hard to find.
8. **Assignment lacks context.** The picker shows people, not their day. The BE sheet lists names only
   (`BE/assign-sheet--light.png`). No "best fit" (free at that time, right specialty, load today).
9. **No tablet or wide layout.** No rail, two-pane or width breakpoints for the shell; a salon reception tablet gets
   a stretched phone UI.

### Minor
10. Domain control repeats on every tab and takes a row; pending work in the other domain is not signalled.
11. Order detail stacks three full-width buttons, with «Отменить заказ» as large as the main action; the empty
    6-step timeline pushes comment and photos down (`HS/order_detail.png`).
12. Weak empty states: a generic inbox icon, "Обновить" as the main button (`HS/disputes--light.png`).
13. The customer call returns a mock session and opens an explanatory dialog (`incoming_order_screen.dart` `_call`).
14. Contrast: muted `#777187` on page 4.38:1 (V2 audit); 10 px navigation and 11 px chip/grid text are small.
15. Three visual generations coexist (gradient-header Today summary, V2 cards, older Figma frames).

## 4. Best practice applied

| Principle | Source | Use in V3 |
|---|---|---|
| Unassigned work is a visible queue, placed onto a technician timeline; zero unassigned = day covered | [ServiceTitan](https://help.servicetitan.com/docs/dispatch-and-track-your-technicians) (search summary) | «Без мастера» lane and counter |
| Dispatchers focus on exceptions | [ServiceNow Dispatcher Workspace](https://www.servicenow.com/products/dispatcher-workspace.html) | Today = action inbox |
| Home combines the day's visits with an admin to-do list | [Jobber Home](https://help.getjobber.com/en/articles/home-in-the-jobber-app/) | Inbox first, then day load |
| Tap an empty slot to create; drag to move, with conflict confirmation; offer non-drag move too | [Fresha create](https://www.fresha.com/help-center/knowledge-base/calendar/101221-create-appointments-1), [reschedule](https://www.fresha.com/help-center/knowledge-base/calendar/263-reschedule-appointments), [Square](https://squareup.com/help/us/en/article/5349-manage-your-appointment-calendar) | Slot tap; move sheet |
| Dragging needs a single-pointer alternative (2.5.7, AA) | [W3C](https://www.w3.org/WAI/WCAG22/Understanding/dragging-movements.html) | «Перенести» always available |
| Frequent features first, at most two disclosure levels | [NN/g](https://www.nngroup.com/articles/progressive-disclosure/) | Card, then sheet or detail |
| 3-5 bottom destinations; rail on wider windows | [Android](https://developer.android.com/develop/ui/compose/components/navigation-bar), [adaptive](https://developer.android.com/develop/adaptive-apps/guides/build-adaptive-navigation) | 5 tabs, rail from 600 dp |

## 5. V3 information architecture

Bottom navigation (rail ≥600 dp, list-detail ≥840 dp):

| Tab | Content |
|---|---|
| **Сегодня** | Action inbox, day load, money today |
| **Заказы** / Записи | Queue and history; search, filters |
| **График** | Day by master (default), week, month; hours and time off live here |
| **Команда** | People, load, invites, employee card |
| **Бизнес** (replaces Профиль) | Money, analytics, services, reviews, disputes, company; account and app settings behind an avatar |

- Global «+» on Сегодня, Заказы, График: BE walk-in and block time; HS block time only if the backend supports it
  (company-side order creation does not exist, so no HS «new order» control).
- Domain switch becomes a compact header chip («Дом и ремонт ▾»), only for companies with both domains; a badge
  marks waiting work in the other domain.
- Notifications: bell in every root header. Language RU/KK/EN and theme in account settings.

## 6. Redesigned flows

1. **Decide and assign (HS), 2 taps.** Inbox card shows countdown, service, time, district, price, client and a
   suggested free master. «Принять» opens one sheet: masters with their day strip, best fit preselected, «Принять и
   назначить»; secondary «Принять без мастера». Client chains `confirm` then `assign`; if `assign` fails, say
   "accepted, not assigned" and keep the card in «Без мастера». Decline stays a reason screen. Same component and
   behaviour from every entry point; no separate success screen.
2. **Plan the day.** Master lanes plus «Без мастера» lane; tap an unassigned block to assign; tap an order to open a
   sheet; «Перенести» offers server slots (drag is an optional later enhancement).
3. **Walk-in (BE), about 4 taps.** Tap a free cell: master, date and time prefilled; choose service, name, save.
4. **Order detail.** Header (status, time, price, client), one primary action for the current state, compact
   progress bar (expand for history), then photos, estimate, comment; reschedule, replace, cancel in an overflow or
   quiet secondary row, cancel confirmed.
5. **Owner glance.** Today: "N need a decision, M unassigned, K in progress, ₸ confirmed today"; each is a filter.

## 7. Key screens to design first

| # | Screen (variants to compare) | Content priority | Real data |
|---|---|---|---|
| 1 | Today (A inbox-first, B timeline-first, C metrics-first) | deadline decisions; unassigned; in progress; today load; money | partner bookings/appointments (`decisionDeadline`, status, slot), `finance/summary`, notifications, specialists |
| 2 | Decide and assign sheet | countdown, job, masters with load and fit, one CTA | booking, specialists, specialist schedule and stats, `confirm`, `assign` |
| 3 | Orders list (A dense rows, B cards) | status segments with counts; time, service, master, price; one inline action | bookings list; BE appointments with `status/from/to/page` |
| 4 | Day schedule (A master columns, B stacked lanes per master) | now line, unassigned, blocks, free cells, time off | appointments by date, specialists, hours, time-off (BE); bookings `slotMinutes` (HS) |
| 5 | Order / booking detail | state and next action; client; where and when; progress; evidence | booking, events, estimates, photos, work report, payment, review, disputes |
| 6 | New walk-in and block time (BE) | prefilled slot, service, client, price | `POST partner/appointments`, services, time-off |
| 7 | Team and employee card | on shift now, next job, load, invite state | specialists, `stats`, `schedule`, `team-stats` (HS) |
| 8 | Business hub with money | payments to verify, confirmed income, period, links | `finance/summary`, `finance/report`, `payments`; BE `reports/finance` |
| 9 | Service editor / wizard | photo, name, price, duration, publication state | services, gallery, categories, addons |
| 10 | Tablet schedule + detail (two-pane) | screen 4 with screen 5 beside it | same |

Each in light and dark; check KK string lengths and 200% text on 1-4. Visual direction: dense but calm, violet for
action only, status by colour plus icon plus text, 48 dp targets, photos for services and staff only when uploaded,
illustrations for empty states. Motion: card resolves and leaves the inbox; countdown turns warning under 10 min.

## 8. Backend changes

None is **required** for the V3 structure: inbox, lanes, chained accept-and-assign, BE slot booking and the hub work
on current APIs. Verify before build: BE payments waiting for the salon may need one request per appointment.

Optional, in order of value (hide the element until it exists):
1. `GET partner/today` aggregate (counts, deadlines, unassigned, money) to avoid several list calls.
2. Date-range and pagination on HS `partner/booking-requests` (today it returns the whole list, status filter only).
3. Atomic confirm-with-specialist for HS (BE `confirm` already accepts `specialistId`).
4. Assignment candidates endpoint: availability, conflicts and load for a slot.
5. Cross-domain pending count for the domain chip (or the client calls both services).
6. HS company time blocks / breaks; HS company-created order; clients directory; reply to review; order chat; real
   telephony behind `call`. Each is a product decision, not assumed by V3.

## 9. Success measures (to test on prototype, then in app)

HS accept and assign in 2 taps within 15 s; oldest deadline visible on open without scrolling; unassigned count found
in one glance; walk-in under 30 s; at least 5 orders visible per phone screen in the list.
