# ZANGAR Control: V3 UX research and audit

Date 2026-12-30. Read-only audit; no code, Figma or backend changes.

## 1. Evidence

- Current build rendered with `apps/zangar_control/test/v2_shots_test.dart` (fake data, RU, light, 1193×862 and 390×844,
  36 captures; `ZANGAR_SHOTS`/`ZANGAR_FONTS`/`ZANGAR_DESIGN_FONTS`, see `test/support/shot.dart`). Below: `shot:<name>`.
  The renders were written to a temporary folder; rerun the test to reproduce.
- Real DEV captures (older build in places): `design/verification/control/dev-*.png`.
- Not checked: KK locale, desktop dark, screen reader, keyboard traversal (read from code only), Beauty screens rendered,
  real operator data volumes. No operators were interviewed; tasks are inferred from screens and APIs.

## 2. Users and jobs

Operators with permission-scoped roles (`admin/access.dart`). Jobs, by assumed frequency: (1) see what needs action
now; (2) work queues: problem orders, disputes, support, partner applications, specialist requests, reviews;
(3) find one order, client, company or specialist during a contact; (4) manage catalog, home screen, marketing,
geography; (5) finance and reports; (6) admins, audit, flags, infrastructure.

## 3. Main tasks today (taps from Home, desktop; phone adds 1 for anything under "Ещё")

| Task | Path | Taps / screens |
|---|---|---|
| Open a problem order | "Требуют внимания" card → "Проблемные" chip → row | 3 / 3 |
| Approve partner application | Модерация → Проверить → Начать проверку → scroll, confirm authority → Одобрить | 5 / 3 |
| Publish a review | Модерация → Отзывы → Опубликовать (+ reason dialog for some setups) | 3–4 / 1 |
| Resolve a dispute | Споры и поддержка → row → decision form → decide | 3 + typing / 3 |
| Answer a support request | Споры и поддержка → Вопросы → row → reply | 4 + typing / 3 |
| Client calls about an order | Клиенты → search name or ID → card → orders tab → order | 4 + typing / 4 |
| Find a section | scan 21 flat sidebar items, scroll | 1–2 |

## 4. Problems

Severity: S1 blocks or misleads daily work, S2 slows it often, S3 polish.

| # | Sev | Problem | Evidence |
|---|---|---|---|
| P1 | S1 | No single work inbox. "Модерация" holds only partners, specialists, reviews; disputes and support live elsewhere, problem orders in a third place. No counts or age on any navigation item, so the operator visits each section to learn whether work exists. | `shot:moderation`, `shot:disputes`, `control_sidebar.dart` (no badges) |
| P2 | S1 | "Требуют внимания" and "Заказы" cards both call the same `go(orders)`: the attention card opens all orders, unfiltered. | `overview_kpis.dart` `problemsCard`, `home_services_router.dart` `onOrders` |
| P3 | S1 | Home is not an operations view: large direction hero, period chips, vanity totals (clients, companies), empty chart boxes and shortcuts that repeat the sidebar; the queues are below the fold. On phone the first screen is hero + 3 stacked cards, no queue. | `shot:dashboard`, `shot:dashboard-phone`, `overview_screen.dart` |
| P4 | S1 | 21 sidebar destinations, one level, no grouping; does not fit 862 px, so Home or Settings scroll out of view. | `control_section.dart`, `shot:clients`, `shot:audit` |
| P5 | S2 | No global search or deep jump from the header. Each list has its own search with different keys (orders: №/client/service/address; clients: name/ID; specialists: name/company/phone). | `shot:orders`, `shot:clients`, `shot:team` |
| P6 | S2 | Lists do not use desktop width: two-line cards with a status pill far right, no columns, sorting or comparison (specialists, catalog, clients). Tables that exist have no sorting, column choice, row selection or bulk actions. | `shot:team`, `shot:catalog`, `ui/table/table_kit.dart` |
| P7 | S2 | Every row opens a full page that replaces the list; filter position, scroll and "next item" are lost as working context. The order page doubles the header ("Заказы" + "Заказ") and puts 7 tabs under a summary full of dashes; primary content is a 7-step timeline with "—". | `shot:detail` |
| P8 | S2 | Review queue offers only "Опубликовать": no photos, no keep-hidden decision, so items never leave the queue. Partner card shows name and one sentence, no city, age or completeness; decision buttons sit after all fields. | `moderation_screen.dart`, `applications_screen.dart`, `shot:moderation` |
| P9 | S2 | No age, deadline, owner or "being handled" sign in the unified queues, although support already has SLA `overdue` and assignment and disputes accept `sort=oldest`. Two operators can work the same item. | `support_sla_api.dart`, `dispute_cases_api.dart`, `shot:support` |
| P10 | S2 | Disputes screen: 4 KPI tiles + 2 chip rows + search push the first row past mid-screen (desktop) and about two thirds down the phone screen; one dispute is restated four times. | `shot:disputes`, `shot:disputes-phone` |
| P11 | S2 | Phone: disputes and support (most time-critical) are under "Ещё"; the hamburger and "Ещё" open the same drawer; title truncates "Споры и подде…". | `shot:support-phone`, `control_shell.dart` |
| P12 | S2 | Without permission the screen still draws header, tabs, KPI dashes, search and chips, then a lock. | `dev-51520168657-finance-dark.png`, `dev-51520168657-disputes.png` |
| P13 | S3 | Low-value chrome: explanatory subtitle on each page, a separate refresh on a realtime app, a primary "Обновить" button as the empty-state action, status pills wrapping to two lines. | `shot:orders`, `shot:support`, `shot:finance` |
| P14 | S3 | No keyboard model beyond default focus traversal (no shortcuts found in `lib`). | code search |

Keep: server paging and URL-safe deep links (`/control/orders|disputes|applications/<id>`), realtime refresh, fail-closed
permissions, honest "unavailable" states, audit trail, existing table/pager kit, direction switch.

## 5. Principles applied

- Tables serve four jobs: find, compare, view/edit one row, act on rows; readable first column, frozen header and first
  column, visible active filters, non-modal side panel, batch actions with checkboxes
  ([NN/g, Data tables](https://www.nngroup.com/articles/data-tables/)).
- Complex apps: teach faster paths in context, allow flexible task order, help users resume after interruption, easy
  move between primary and secondary information, cut clutter without cutting capability
  ([NN/g, complex applications](https://www.nngroup.com/articles/complex-application-design/)).
- Queues: show item age, bring history into the item view, prevent duplicate handling, do not make an item vanish before
  follow-up actions are done. From a study of volunteer Reddit moderators, so an analogy, not proof for Control
  ([In the Queue](https://arxiv.org/html/2509.07314v2)).
- Grid keyboard: arrows move cells, Home/End, Page Up/Down, Enter into cell, Escape back
  ([W3C ARIA grid](https://www.w3.org/WAI/ARIA/apg/patterns/grid/)).
- Don't convey state by row highlight alone; label row actions uniquely
  ([Atlassian table guidance](https://atlassian.design/components/dynamic-table/usage)).
- Targets at least 24×24 CSS px (keep ZANGAR's 48 on touch)
  ([WCAG 2.5.8](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html)).
- Ctrl/Cmd+K with a visible search trigger; practitioner convention, not a standard
  ([overview](https://www.saasframe.io/md/blog/saas-search-modal-ux-examples)).

## 6. V3 information architecture

Six groups instead of 21 items. Existing sections become pages or tabs; permissions still hide them.

| Group | Contains |
|---|---|
| **Сегодня** | action inbox summary, events, today's numbers |
| **Очереди** (badge) | Problem orders, Disputes, Support, Partners, Specialists, Reviews |
| **Каталог записей** | Orders, Clients, Companies, Specialists |
| **Витрина** | Services/categories/cities, Home screen, Marketing, Geography |
| **Деньги и данные** | Finance, Analytics |
| **Платформа** | Admins and roles, Audit, Flags, Infrastructure, Settings, My security |

- Desktop (≥1200): grouped sidebar (collapsible to rail) + top bar with search/Ctrl+K, direction switch, events bell,
  account. Queues use three panes: queue list | item | context (client, company, history).
- 960–1199: rail; context pane becomes a drawer. Phone: **Сегодня · Очереди · Заказы · Поиск · Ещё**; queues are
  list → full item with a sticky decision bar. Heavy editors (home screen, zones, marketing) stay desktop-first.
- Direction (Дом и ремонт / Красота) is a top-bar scope that filters the same IA; Beauty stays inactive in Production.
- Identity: shared ZANGAR violet and type, but tuned for density: neutral surfaces, violet only for action and
  selection, no gradient hero, one status palette with icon + text, 40–44 px rows with a comfortable option, tabular
  numerals, RU/KK-tolerant column widths, light and dark.

## 7. Redesigned flows

1. **Triage:** Сегодня lists queues with open / overdue / oldest age; one tap opens the queue pre-filtered and oldest
   first (problem order: 3 → 2 taps).
2. **Queue work:** select item → decide in the panel → next item loads automatically; J/K move, Enter opens, decision
   keys never fire a destructive action without confirmation. Nothing navigates away.
3. **Partner approval:** summary with completeness checklist, documents and history side by side; sticky bar
   "Начать проверку / Одобрить / Вернуть на доработку"; same backend steps, no scrolling to decide.
4. **Contact lookup:** Ctrl+K → №, name or ID → result grouped by type → order panel (4 taps → 1 shortcut + pick).
5. **Lists:** real tables with sticky header, saved views (stored per device first), column choice, CSV export where it
   exists; bulk only where safe (assign support, publish reviews), with count and per-row result.
6. **No access:** one clear state with the missing permission, nothing else drawn.

### Variants to draw in Figma (compare, then pick)

Criteria: taps and pointer travel per decision, rows visible at 1440×900, context without leaving, fit at 960 and 390,
keyboard operability, Flutter cost.

- Queue: A three-pane; B table + overlay side panel; C card board by state. Expected winner A for queues, B for records.
- Сегодня: A queue list with SLA; B KPI tile dashboard; C timeline feed. Expected A.
- Navigation: A grouped sidebar; B rail + second-level panel. Expected A, B as the collapsed state.

## 8. Key screens to design first

| # | Screen | Content priority | Real data |
|---|---|---|---|
| 1 | Shell (nav, top bar, Ctrl+K, direction) desktop + phone | groups, counts, search | permissions `/control/me`, list counts, `/control/notifications` |
| 2 | Сегодня | queues (overdue first) → critical events → today's orders/revenue | `/control/dashboard`, `/control/dashboard/insights`, `/control/events`, orders summary counts, `/control/support/queue`, `/control/dispute-cases` |
| 3 | Queue workspace: disputes | age, type, amount → evidence, chat, finance → decision | `dispute-cases` (+`/{id}`, `/decision`), dispute messages and photos |
| 4 | Queue workspace: support | SLA, priority, assignee → thread, order context, internal notes | `/control/support/queue`, `/support/sla`, assignment, priority, notes, messages |
| 5 | Orders table + order side panel | problem flag, status, slot, parties → cancel/reschedule, chat, payment, history | `/api/v1/control/orders`, `/details`, `/communications`, `/notes`, `/cancel`, `/reschedule` |
| 6 | Moderation: partner application | completeness → data, logo, history → decision | `/control/business-applications` (+history, logo) |
| 7 | Moderation: reviews and specialists | content, photos, rating → publish / approve | `/control/reviews`, `/{id}`, photos, complaints, specialist requests |
| 8 | Client 360 | identity, orders, disputes, block (by permission); no phone or address by design (ADR-017) | `/control/clients/page`, order history |
| 9 | Finance payments | failed/refund first → filters → payment panel, export | `/control/payments`, `/totals`, `/report`, `/{id}/settlement` |
| 10 | States kit | loading, empty, no access, offline, error, dark, RU/KK/EN long strings | n/a |

Do not draw actions without an API: create order, assign or change specialist, add branch, add client, create flag,
edit permission matrix (see `design-v2/control.md`). Sign-in keeps Keycloak/ADR-009.

## 9. Backend changes

None are required to ship V3 IA, the shell, queue layouts, side panels or tables: they can use existing endpoints, with
search limited to what each list already accepts.

Optional, in value order (each needs its owner agent; verify against the contract before design promises it):

1. `GET /control/inbox/counts`: open, overdue, oldest per queue (avoids several list reads for badges; capped lists
   can only show "≥N").
2. `GET /control/search?q=`: permission-filtered, audited lookup across orders, clients, companies, specialists.
   Without it Ctrl+K fans out to existing list searches. Phone search would need an ADR (client directory holds none).
3. `sort` on `/api/v1/control/orders` (fixed newest-first today) for oldest/slot ordering.
4. Claim/assignment with expiry for disputes, applications and reviews (support already assigns).
5. An explicit "keep hidden / reject" review decision if not expressible by the current publish flag and complaints,
   so the queue can be emptied.
6. Server-side saved views (device storage is enough for the first release).
7. Bulk endpoints with per-item results (client-side loops are acceptable at first for small selections).

## 10. Success measures (to baseline before rollout)

Taps and seconds to decide one dispute, support request and application; time from sign-in to first action; share of
items opened oldest/overdue first; queue age p90; wrong-decision reversals. No baseline exists today.
