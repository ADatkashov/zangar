# ZANGAR V3: cross-app consistency pass

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, pages V3 Client, Business, Pro, Control, Components. Design only: no app code, no commits, no purchases. Current brand marks are kept (the new logo is not approved).

## What changed

- Pro navigation: 5 tabs again, with «Заказы» (KK «Тапсырыстар», EN "Orders") in second place, as in the app. `V3/NavBar/Pro` gained `Label 5` and `Active=5`; all Pro instances and the 200% and tablet specimens carry the tab. Beauty uses «Записи».
- Pro Orders tab added in RU light, dark, KK, EN: all, new (empty state with refresh), active, history, filters.
- Pro 320, 360, 412, 200% and tablet specimens: card chevron and the bottom Accept/Decline zone (stacked at 200%).
- Beauty new appointment: actions moved to the bottom action zone.
- "Request sent" snackbar after problem report and reschedule request (app `requestSent` text).
- Client work result: the dispute button reads «Есть замечания» / «Ескертулер бар» / "I have remarks". The hub and payment dispute entries keep «Сообщить о проблеме».
- Client categories: cleaning, climate, electric and plumbing open their own list in all four variants.
- Beauty not in Production: designer notes outside the screens in Pro and Business; Pro sections are labelled DEV only.
- Status terms and tones: Cancelled is neutral in Pro and Control, KK «Болдырылмады»; assigned is info in Pro; Rejected is danger, Approved and Published are success in Control; the completed status of Home Services orders reads «Выполнен» / «Орындалды» / "Completed" in Client, Business and Pro, as in the app status strings.
- Offline state: Business and Client use the same wording as Pro.
- Shared components: Segmented fills its height and centres labels; library Control sidebar has «Защита и доверие»; V3 maps in Pro and Control dark sections use the dark variant.
- Prototype hotspots smaller than the target minimum moved to the whole row or screen (Business storyboard labels, Control table dividers and search icon). Business section overlap removed.

## Check results after the last edit

Links, targets and reachability were re-run on Client, Pro and Business after the status wording change; Control was not edited by it.

| Page | Frames | Broken links | Unreachable | Dead ends | Small targets |
|---|---|---|---|---|---|
| Client | 558 | 0 | 46, all variants or size specimens | 0 | 0 |
| Business | 667 | 0 | 59, all comparison or size specimens | 0 | 0 |
| Pro | 587 | 0 | 0 | 0 | 0 |
| Control | 815 | 0 | 27, all adaptive specimens | 0 | 0 |

Minimum target: 48 px, 36 px on Control desktop. Control light was re-run after the hotspot move.

Automated text checks flag, and the flags were reviewed as acceptable:

- Client and Business: disabled buttons and taken time slots are below 4.5:1 (disabled controls are exempt). Day-view event labels are reported as 1.11:1 because the check reads the lane behind the coloured bar; on screen they are white on colour. Adjacent-month dates in the Business month view are dimmed (3.46:1), a minor point.
- Client Home carousel and Business order filter chips run past the screen edge. They are meant to scroll, but the Business chip rows are not set to scroll in the prototype.
- Control finance at 390 px: tabs scroll, with a chevron.

## Still inconsistent

- Brand header differs per app, mirroring the current code: Client Home uses the slanted Z mark (component name `Logo/Proposed V3` is misleading), splash and signed-out keep the gem; Business, Pro and Control use text marks. `V3/AppBar Home` itself still shows the gem.
- Completed wording inside the app itself is not uniform, and the Flutter transfer needs one decision: Control orders use «Завершён» / «Аяқталды» (kept in the Control mockups); Pro `donePill` says «Завершён» (mockups now say «Выполнен»); the Business completion dialog quotes «Завершён»; Beauty strings use «Завершена» in Client and Business and «Выполнена» in Pro (mockups follow each app).
- Pro tabs «Сегодня» and «Расписание» versus app «Главная» and «Календарь».
- Control local sidebar labels «Новые компании» / «Специалисты» differ from the library «Партнёры» / «Мастера».
- Error state titles differ by context; dialogs and toasts were only spot-checked.
- Client Repair, Furniture assembly, Appliances and Other still open the popular list: there are no frames for them. The cleaning, climate and electric rows open the faucet service details.
- Pro second sample order (№Z-100047) is invented sample data and opens the faucet order details.
- No compact `CategoryCard` variant was added (the hub uses detached copies).
- `components.md` still lists `V3/NavBar/Pro` with 4 items.

## Not verified

- Presentation mode click-through by hand; only the reaction graph was checked by script.
- Real devices, screen readers, real users.
- KK wording by a native speaker.
- Orders screen at 320, 200% and tablet: no specimens exist.
- Business dark maps: no map variant change was made or checked there.
- Screenshots covered samples of the changed screens, not every frame or every component instance.

## Visible defects fixed afterwards (2026-12-30)

- Pro: one address for the 17:00 order, one status for the 14:00 order, estimate title matches the tap job, order filters in one row, map labels under the route hidden.
- Client: map pin and route, payment note block, date/time chip spacing, duplicate chat action on "en route", 200 % search wraps, tablet layouts use the width.
- Business: order filter chips wrap, Today list ends on a full row, larger schedule lanes and labels, conflict screen shows the order, 200 % shows the full category name, tablet layouts use both columns.
- Control: white add icon; no-access screen uses the app strings (the app does not show the permission code on Clients); overdue caption gives the oldest age; 390 finance metrics in a 2x2 grid; library sidebar labels match V3.

Re-checked per page: 0 broken links, 0 undersized targets, 0 dead ends. Unreachable frames are unchanged (variants and size specimens): Client 46, Business 59, Pro 0, Control 27 adaptive specimens.
Still open: brand marks, "bps", double Control wordmark, Pro tab names (owner decisions); empty lower areas on some tablet screens; tight bottom-bar labels in Pro at 200 %.
