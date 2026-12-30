# ZANGAR V3 Business: final UX audit

Date: 2026-12-30. Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page `V3 — Business` (`81:238`).
Design only: no app code and no commits. Current marks are kept; the new logo is not used.
Judged as a company owner, a dispatcher and a salon administrator.

## Method and limits

Presentation mode cannot be run from this environment. Scenarios were walked by reading the actual
prototype reactions from the flow starts (path search over the RU light frames), and the screens were
reviewed by screenshot (all 152 RU light screens, the size and 200% frames before the fixes; the changed
screens and samples in dark, KK and EN after them). Nothing was tried on a device or with real users.

## Scenarios and taps

Taps are counted from Today unless stated; automatic transitions and typing are not counted.

| Scenario | Path (frames) | Taps | Note |
| --- | --- | --- | --- |
| Register and pass moderation, from splash | 002-003-005-006-007-008-009-011-020 | 8 | Rejected branch: 009-010 |
| Accept and assign the suggested specialist | 020-040-042-043 | 2 | 3 with another specialist |
| Reject a request | 020-051-030 | 2 | |
| Reschedule | 020-034-052-034 | 3 | |
| Change specialist | 020-034-047-034 | 3 | |
| Cancel an order | 020-034-050-058 | 3 | |
| Edit and send an estimate | 020-034-053-054-053 | 4 | |
| Complete a job | 020-035-056-037 | 3 | |
| Confirm a transfer payment | 020-112-113-112 | 3 | Was not visible on Today before this round |
| Open the schedule | 020-060 | 1 | |
| Open a specialist | 020-070-072 | 2 | |
| Deactivate a specialist | 020-035-072-074-075 | 4 | Blocked while orders are open |
| Salon invite code | 020-070-140-159-161-162 | 5 | Beauty only, not active in Production |
| Add a service | 020-110-090-092, then 5 steps | 3 to start | |
| Finances | 020-110-112 | 2 | |
| App settings | 020-110-132 | 2 | Now also a gear in the Business header |
| Support | splash to 010-012-013 | 9 | Only for a rejected applicant |

## Findings and fixes

All fixes are applied to RU light, dark, KK and EN; size and 200% frames got them only in part (for
example, the payment row is not on the 320, 360 and 200% copies of 020).

| Severity | Finding | Fix |
| --- | --- | --- |
| Major | A payment claim waiting for review did not show on Today | Row on 020, 043, 044, leading to 112 |
| Major | 189 (no company): no way out, tabs led to data of a company that does not exist | Tabs and direction switch removed, "Sign out" added |
| Major | 190 (conflict): dead end | "Open order" leading to 034 |
| Major | Schedule blocks did not say what the work was | Lane headers name the services; the agenda below already names clients |
| Major | At 200% orders, team and schedule showed little or nothing on the first screen | Shorter direction switch, search as a header icon, one-row scrollable chips, compact day and date controls on 060 |
| Minor | Static "Ниже ещё" bars looked like an unclear link or button | Replaced by a fade |
| Minor | At 320 and 360 order titles were cut with an ellipsis | Titles wrap |
| Minor | Settings were below the fold on the Business hub | Gear in the header of 110 and 171 |
| Minor | 032 showed two status signals; 039 had two close buttons | Extra one hidden |
| Minor | Invite code was a row of dots | Sample code in the server format `XXXX-XXXX-XXXX-XXXX` |
| Minor | Demo data disagreed on 073, 074, 075 | Experience, specialist and his two orders aligned |
| Quality | Category choice and service lists were plain form lists | Photo category grid (092), photo thumbnails (090, 101, 103, 104) |
| Copy | Salon flow name did not say its status | "Салон (Beauty, не активирован в Production)" |

## Remaining

Major:
- Support exists only for a rejected applicant. A working company has no way to reach ZANGAR from the app.
  This matches the current app ("Чат поддержки пока не подключён") and needs a product and backend decision.
- A dispatcher cannot really call the client: telephony is in test mode and the number is hidden.

Minor:
- Beauty switch is visible on root screens for dual-direction companies; only flow names say it is not active.
  Before release, hide it in Production or label it on screen.
- Prototype limits: most list rows open the same order (№Z-100042, "Замена смесителя"); list filter chips
  and "Прочитать все" do nothing; the same order number is used for pending and paid storyboard states.
- At 200% the chip rows on 030, 070, 090 scroll sideways; on 060 the month/week choice and date strip are
  collapsed into two dropdown-style chips, which have no designed picker.
- Size and 200% frames are static copies with detached parts: component changes do not reach them.
- Six tap targets per variant are under 48 px (009, 020, 035, 040, 081, 140).
- `screens-business.md` is older than the frames.

## Checks after the edits

667 frames, script checks:
- Contrast: 15,543 text nodes measured, 0 failures (schedule block labels measured against the block under them).
  Text on gradients was not measured.
- Text outside the frame: 0. Cyrillic in EN: only the language names "Русский" and "Қазақша".
- Placeholder pattern hits: 4, all the real field label "Имя".
- Overlaps: 5 hits on 110 at 200% were the list running under the tab bar; the list was then clipped at
  the bar (the overlap script was not rerun after that resize). The script skips screens with sheets,
  dialogs or fades; those rely on the screenshot review.
- Prototype: 1956 navigate, 524 back, 60 flow starts, 0 missing destinations, 0 cross-variant links,
  0 frames without reactions; unreachable only the 4 comparison options.

## Unverified

Presentation mode, scrolling and overlay behaviour; devices; screen readers; real users; KK wording by a
native speaker; the payment-claim count on Today against the API; screenshots of every frame after the
edits (samples only in dark, KK, EN and sizes).

## Flow starting points (RU light)

Link form: `https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=<id>&starting-point-node-id=<id>`

| Flow | Node | Prototype |
| --- | --- | --- |
| Вход и регистрация | `81:250` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=81-250&starting-point-node-id=81-250 |
| Сегодня | `81:3843` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=81-3843&starting-point-node-id=81-3843 |
| Заказы | `81:14147` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=81-14147&starting-point-node-id=81-14147 |
| График | `81:18784` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=81-18784&starting-point-node-id=81-18784 |
| Уведомления | `81:4514` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=81-4514&starting-point-node-id=81-4514 |
| Салон (Beauty, не активирован в Production) | `82:46025` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-46025&starting-point-node-id=82-46025 |
| Состояние: всё сделано | `82:57108` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-57108&starting-point-node-id=82-57108 |
| Состояние: заказов нет | `82:57177` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-57177&starting-point-node-id=82-57177 |
| Состояние: ошибка загрузки | `82:57495` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-57495&starting-point-node-id=82-57495 |
| Состояние: нет соединения | `82:57564` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-57564&starting-point-node-id=82-57564 |
| Состояние: офлайн | `82:57643` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-57643&starting-point-node-id=82-57643 |
| Состояние: нет доступа | `82:57708` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-57708&starting-point-node-id=82-57708 |
| Состояние: не привязан | `82:57777` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-57777&starting-point-node-id=82-57777 |
| Состояние: конфликт | `82:57844` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-57844&starting-point-node-id=82-57844 |
| Состояние: компания не открылась | `82:57885` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81-238&node-id=82-57885&starting-point-node-id=82-57885 |

Dark, KK and EN have the same 15 starts each (for example Сегодня: dark `93:133284`, KK `93:137503`,
EN `93:141722`).
