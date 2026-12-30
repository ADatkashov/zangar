# ZANGAR Business V3 — final screens

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page **V3 — Business** (`81:238`). 158 screen frames in 12 sections
(3 of them are comparison variants). 390×844, Work theme, built from `V3/*` components, `V3/Color`
variables and `V3/*` text styles. `02 — Business` was only read. No app code, shared component or registry
changed. Design only: no Flutter tests were run. RU and light unless marked otherwise.

## Variants compared

### Today (section `81:6289`)

| Variant | Node | Verdict and reason |
|---|---|---|
| A — decision inbox | `81:3843` | **Kept.** Response deadline, unassigned work and money are visible together. The urgent request can be accepted with one tap without scrolling. |
| B — day timeline | `81:4248` | Rejected. The deadline shrinks to a banner and decisions need scrolling or an extra tap. |
| C — metrics first | `81:4358` | Rejected. Mostly numbers. Actionable items are pushed below the fold. |

### Schedule (section `81:20706`)

| Variant | Node | Verdict and reason |
|---|---|---|
| A — one lane per master, time runs down | `81:18784` | **Kept.** Gaps, overlaps and the "no master" lane are readable and blocks are large enough to tap. Cost: only three lanes fit at 390 pt, the rest need horizontal scrolling. |
| B — one row per master, time runs across | `81:19045` | Rejected. All masters fit, but labels are tiny and blocks are too small to tap. |

This is a design judgement. Neither was tested with users.

## Screens

Names in Figma are `BZ-V3-<no> · …`.

### 1 · Sign-in and company registration (`81:822`)
001 splash `81:250` · 002 phone `81:294` · 003 code, 6 digits `81:332` · 004 wrong code `81:386` ·
005 representative `81:469` · 006 company `81:533` · 007 profile `81:623` · 008 review `81:691` ·
009 pending `81:739` · 010 rejected `81:779` · 011 connected `81:809`

### 2 · Today (`81:6289`)
020 A `81:3843` · 021 dark `81:3987` · 022 KK `81:4126` · 023 B `81:4248` · 024 C `81:4358` ·
025 notifications `81:4514` · 026 domain switch `81:4617`

### 3 · Orders and order details (`81:15768`)
030 list `81:14147` · 031 filter and search `81:14263` · 032 new `81:14381` · 033 no master `81:14469` ·
034 assigned `81:14585` · 035 in progress `81:14707` · 036 in progress dark `81:14829` ·
037 payment to verify `81:14926` · 038 actions `81:14984` · 039 call, test mode `81:15108` ·
050 cancel `81:15178` · 051 decline reason `81:15239` · 052 reschedule `81:15313` · 053 estimate `81:15378` ·
054 estimate edit `81:15469` · 055 photo report `81:15512` · 056 complete `81:15567` · 057 history `81:15669` ·
058 cancelled `81:15746`

### 4 · Accept and assign (`81:6290`)
040 sheet `81:4791` · 041 dark `81:4998` · 042 sending `81:5201` · 043 accepted and assigned `81:5384` ·
044 accepted without master `81:5513` · 045 accepted, assignment failed `81:5642` · 046 time expired `81:5848` ·
047 replace master `81:5995` · 048 assign `81:6175`

### 5 · Schedule (`81:20706`)
060 lanes A `81:18784` · 061 dark `81:18930` · 062 variant B `81:19045` · 063 week `81:19183` ·
064 month `81:19376` · 065 order preview `81:19517` · 066 company hours `81:19664` ·
067 master hours `81:19749` · 068 assign from "no master" `82:57915`

### 6 · Team (`81:20707`)
070 list `81:19854` · 071 add `81:19964` · 072 profile `81:20082` · 073 edit `81:20149` ·
074 deactivate `81:20181` · 075 deactivate with live orders `81:20264` · 076 ZANGAR Pro link `81:20335` ·
077 invite `81:20384` · 078 team statistics `81:20485` · 079 reviews `81:20553` · 080 orders `81:20620` ·
081 activity calendar `81:20684`

### 7 · Services and prices (`81:32522`)
090 list `81:30406` · 091 details `81:30489` · 092–096 wizard `81:30549` `81:30620` `81:30697` `81:30747`
`81:30804` · 097 sent `81:30851` · 098 edit `81:30921` · 099 status `81:30994` · 100 deactivate `81:31017` ·
101 archive `81:31095` · 102 statistics `81:31175` · 103 categories `81:31252` · 104 category services `81:31303` ·
105 delete photo `81:31342`

### 8 · Money, analytics, disputes, reviews (`81:32523`)
110 hub `81:31491` · 111 hub dark `81:31554` · 112 payments and finance `81:31651` · 113 confirm receipt
`81:31680` · 114 reject claim `81:31738` · 115 refund `81:31790` · 116 payment settings `81:31901` ·
117 period `81:31931` · 118 disputes `81:32040` · 119 thread `81:32102` · 120 resolved `81:32143` ·
121 company reviews `81:32194`

### 9 · Company and app settings (`81:32524`)
130 company `81:32253` · 131 edit `81:32333` · 132 app settings `81:32429` · 133 security `81:32470` ·
134 push `81:32500`

### 10 · Beauty salon (`82:49210`) — not activated in Production
140 Today `82:46025` · 141 dark `82:46153` · 142 bookings `82:46294` · 143 filters `82:46352` ·
144 lanes `82:46560` · 145 dark `82:46700` · 146 week `82:46831` · 147 free window `82:46971` ·
148 block time `82:47133` · 149 walk-in `82:47293` · 150 pending `82:47366` · 151 assigned `82:47460` ·
152 in service `82:47528` · 153 completed, payment claim `82:47616` · 154 assign master `82:47672` ·
155 decline `82:47745` · 156 cancel `82:47791` · 157 no-show `82:47837` · 158 reschedule `82:47906` ·
159 team `82:47993` · 160 add master `82:48062` · 161 master `82:48156` · 162 invite code `82:48194` ·
163 salon hours `82:48270` · 164 master hours and breaks `82:48331` · 165 time off `82:48375` ·
166 add time off `82:48397` · 167 services `82:48535` · 168 service `82:48622` · 169 salon profile `82:48692` ·
170 photos `82:48734` · 171 hub `82:48859` · 172 finance `82:48981` · 173 analytics `82:49060` ·
174 reviews `82:49116` · 175 notifications `82:49188`

### 11 · Empty, loading, error, offline (`82:57898`)
180 all done `82:57108` · 181 no orders `82:57177` · 182 no results `82:57265` · 183 no team `82:57334` ·
184 loading `82:57426` · 185 load error `82:57495` · 186 offline `82:57564` · 187 offline with kept data
`82:57643` · 188 no access `82:57708` · 189 account not linked `82:57777` · 190 conflict `82:57844` ·
191 company failed to open `82:57885`

### 12 · Extra order, service and shared dialogs (`82:58718`)
200 work stages and company comment `82:58309` · 201 add stage `82:58332` · 202 edit comment `82:58354` ·
203 comments history `82:58390` · 204 photo viewer `82:58416` · 205 estimate history `82:58459` ·
206 visit fee and extra options `82:58508` · 207 add option `82:58531` · 208 leave without saving `82:58560` ·
209 help `82:58582`

## Prototype

Flow starting points: "Принять и назначить" (`81:3843`), "Ошибка назначения" (`81:5642`),
"График: назначить" (`81:18784`). Linked: urgent request on Today to the decide sheet, accept and assign
through "sending" (0.9 s) to done, accept without master then assign, retry after a failed assignment,
decline reason, assign from the schedule, and the bottom tabs on the main screens. The links were set
through the API (no errors) but were not clicked through in presentation mode.

Two taps from Today to an accepted and assigned order: "Принять", then "Принять и назначить". There is no
separate success screen. If assignment fails, the screen says the order is accepted but has no master.

## Coverage against the current app

Read from `apps/zangar_business/lib`. Mapped to frames:

| App area | Frames |
|---|---|
| Phone sign-in, registration steps, moderation states | 001–011 |
| Overview and Today, notifications, workspace switch | 020–026, 180 |
| Order queue, search, filters | 030, 031, 181, 182 |
| Order: accept, decline, assign, replace, reschedule, cancel, complete, history, call (test mode) | 032–058, 040–048 |
| Estimate, photo report, work stages, company comment | 053–055, 200–205 |
| Payments: confirm, reject, refund, settings, period, finance | 037, 112–117 |
| Disputes and reviews | 118–121 |
| Schedule, company and master hours | 060–068 |
| Team, ZANGAR Pro link, invite, statistics, activity | 070–081 |
| Services, wizard, extras, archive, statistics, categories | 090–105, 206, 207 |
| Company profile, app settings, security, push, help | 130–134, 209 |
| Beauty: home, records, calendar, booking actions, walk-in, block time, team, services, salon, money, reviews, alerts | 140–175 |

## Data honesty and gaps

Computed on the device from data the app already loads (no new endpoint assumed):

- the suggested free master, the "busy until" text and the day load strip in the assign sheet;
- company week and month views and the "no master" counts;
- Beauty salon day counters.

The assignment candidate list, aggregate Today data, date ranges or pagination for Home Services orders,
atomic accept-and-assign and a cross-domain pending count do not exist in the backend. They are optional
improvements listed in `research-business.md`.

Deliberately absent because there is no contract: Home Services company time block, company-created order,
client base, review replies (Home Services), chat, real telephony, schedule exceptions, district names
(the street address is shown instead). The `BE` frames for rooms, branches, clients and chat on
`02 — Business` were not carried over.

Verify against the API before implementation:

- the time a master accepted an order ("Принял заказ в 12:40" on 034);
- the hub figures "Ждут проверки" and "Оплачено" for Home Services;
- whether the role-based "no access" state (188) is reachable in the current app;
- the offline banner with a "data as of" time (187) is a proposal: Beauty keeps the last data and shows
  a message, and the time would have to be recorded by the client.

Design system gaps found (shared components were not edited):

- `StageBar` has five segments; registration has four steps, so the fifth is hidden on 005–008;
- there is no "swap" icon (`refresh` is used), and `ListRow` shows "swap" by default;
- the Figma dialogs always have two buttons (one is hidden on 209).

Placeholders: all names, numbers, prices and dates are sample data. Photos are empty boxes: the product
shows uploaded files only.

## Checks done and not done

Done: section screenshots of the page reviewed and reworked (lane initials, week range, month weekday row,
sheet positions, registration step bar, wrapped and truncated labels, one unbound color). A scripted check
before section 12 found no unbound solid fills outside component instances (dialog scrims excluded).

Not done:

- a separate salon month frame (the app has a month view; it would follow 064);
- EN strings; KK exists only for Today (022), long KK strings elsewhere are unchecked;
- 200% text scale and contrast measurement;
- tablet two-pane and navigation rail layouts;
- dark frames exist only for Today, in-progress order, decide sheet, Home Services hub, both schedules
  and salon Today (021, 036, 041, 061, 111, 141, 145);
- no usability testing; the measures in `research-business.md` are still targets.
