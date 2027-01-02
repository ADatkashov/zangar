# ZANGAR Pro V3 — final screens

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page **V3 — Pro** (`81:237`). 146 screen frames in 13 sections.
Built from `V3/*` components, variables and text styles. Nothing else in the file was edited
(`03 — Pro` was only read). Design only: no app code changed, no Flutter tests run.

## Active job: variants compared (section `81:6806`)

| Variant | Node | Verdict and reason |
|---|---|---|
| A — job stack: job card, stage bar, quick actions, bottom slide action | `81:6807` | **Kept.** The next action stays in one place through every stage. Address, client, call, chat and photos are visible without opening anything. Works for Home Services stages and for Beauty. |
| B — map first | `81:6919` | Rejected. The map dominates the screen, is of little use on site and none for Beauty. Coordinates are optional in the contract. Photos and route data get cut off. |
| C — day agenda | `81:7007` | Rejected. The action moves with the row, targets are small, and the current job loses focus. |

## Screens

Unless marked otherwise, frames are RU and light.

### 2 · Today by stage (`81:1922`)

| Stage | RU | Dark | KK |
|---|---|---|---|
| Accepted | `81:1923` | `81:2425` | `81:2499` |
| En route | `81:2055` | `81:2443` | `81:2626` |
| Arrived | `81:2184` | `81:2463` | `81:2755` |
| In progress | `81:2302` | `81:2476` | `81:2873` |

### 3 · Accept and decline (`81:7117`)
new `81:7118` · new urgent with client photos and words `81:7216` · details before accept `81:7298` ·
decline reason `81:7374` · accepted `81:7437` · after departure: share location and navigator `81:7553` ·
cancelled by client `81:7669` · no longer assigned `81:7729`.

### 4 · Job details (`81:12865`)
details `81:12866` (scrolls; urgent flag, client photos, note, decline) · photo viewer `81:12968` ·
route map `81:12992` · call dialog `81:13034` · chat `81:13095` · chat empty `81:13141` ·
send failed `81:13182` · chat closed `81:13228` · reschedule request `81:13273` · problem report `81:13337`.

### 5 · Price change and extra work (`81:13380`)
none `81:13381` · editor `81:13420` · add line `81:13496` · edit line `81:13622` · preview `81:13743` ·
waiting `81:13793` · approved `81:13848` · rejected `81:13903` · withdraw `81:13962`.

### 6 · Finish and collect money (`81:24284`)
photos before/after `81:24285` · uploading `81:24331` · upload failed `81:24386` · source sheet `81:24442` ·
photo preview `81:24509` · stages and comment `81:24541` · review `81:24616` · blocked by pending price `81:24682` ·
waiting for work confirmation `81:24732` · waiting for payment `81:24774` · collect `81:24816` ·
confirm receipt `81:24890` · confirmed, next job `81:24939` · company confirms `81:24994` ·
amount changed `81:25033` · refunded `81:25091` · completed job report `81:25127`.

### 7 · Schedule (`81:25220`)
day `81:25221` · week `81:25349` · month `81:25457` · history and search `81:25660` · filters `81:25782` ·
company work hours (read only) `81:25902` · availability `81:25950` · Today unavailable `81:26087`.

### 8 · Income (`81:26163`)
month `81:26164` · operations with the 40-order limit `81:26292` · empty month `81:26390`.

### 9 · Sign-in and account states (`81:32661`)
splash `81:32662` · phone `81:32676` · 6-digit code empty `81:32709`, filled `81:32746`, wrong `81:32789`,
expired `81:32836` · waiting for company `81:32880` · invitation `81:32912` · connected `81:32946` ·
not linked `81:32974` · restricted `81:33006` · deactivated `81:33038`.

### 10 · Profile and documents (`81:33070`)
profile `81:33071` · my data and verification `81:33222` · company `81:33282` · specialization `81:33331` ·
rating and reviews `81:33391` · review `81:33436` · settings `81:33508` · language `81:33579` · theme `81:33636` ·
sign out `81:33693` · security `81:33739` · passkey `81:33783` · devices `81:33822` · help `81:33860` ·
support requests `81:33921` · new request `81:33970` · request `81:34018` · disputes `81:34070` ·
dispute `81:34103` · notifications `81:34166`, empty `81:34237`.

### 11 · Beauty specialist (`81:38460`)
Today `81:38461` · new appointment `81:38550` · detail `81:38627` · decline `81:38707` · in progress `81:38743` ·
completed `81:38800` · cancelled or no-show `81:38846` · list `81:38879` · calendar day `81:39003`, week `81:39106` ·
income `81:39198` · profile `81:39270` · invite code `81:39399` · read-only schedule `81:39440` ·
reviews `81:39482` · notifications `81:39520`.

### 12 · Loading, empty, error, offline, conflicts (`81:39580`)
loading `81:39581` · empty Today `81:39650` · load error `81:39713` · server error `81:39776` ·
offline without data `81:39839` · offline with last data `81:39901` · status action failed `81:40003` ·
status changed (409) `81:40105` · slide armed `81:40207` · empty history `81:40305` · empty reviews `81:40338` ·
location denied `81:40371` · Beauty disabled `81:40404`.

### 13 · Dark key screens (`81:40437`)
urgent `81:40438` · details before accept `81:40448` · job details `82:53932` · chat `81:40489` ·
estimate editor `81:40513` · finish review `81:40529` · collect money `81:40542` · next job `81:40560` ·
schedule day `81:40573` · income `81:40594` · profile `81:40639` · code filled `81:40655` ·
Beauty Today `81:40665` · offline with data `81:40685`.

## Prototype

Flow starts: `Pro V3 — job flow` (`81:7118`) and `Pro V3 — urgent assignment` (`81:7216`); 60 linked nodes.

Assignment → accept → slide "Выезжаю" → share and navigator → en route → arrived → in progress →
price, photos, stages → review → waiting for client → collect → confirm → next job → Today.
Chat, call, route, photos, back and both decline entries are linked.

The slide is prototyped as a tap. The prototype was not played through in presentation mode and no
user has tested it.

## Function coverage and data honesty

Checked against `apps/zangar_pro/lib`, `services/home-services/api/openapi.yaml` and `03 — Pro`.

- Jobs carry no price. Money appears only from estimates, payment and income data.
- Income is confirmed client payments (last 40 completed orders), not the specialist's earnings.
- Work hours and the Beauty schedule are set by the company and shown read only. "Add available time" has no API and is omitted.
- Reschedule is a request. Location sharing is opt-in and foreground only. Calls are in test mode.
- Document upload does not exist. Profile shows the verification status only.
- Beauty has no chat, call or add-on work. Prices come from the salon price list.

## Critique and rework

All sections were screenshotted and reviewed. Fixed afterwards: offline icon on non-network warnings;
clock icon on the rating tag; chevrons on rows that do not navigate; five-step bar on the Beauty visit;
unchanged sum on "amount changed"; truncated KK client note; urgent assignment without client photos or
words; no decline entry on accepted job details; implausible placeholder photo; an 18 px overflow on the
accepted Today frames.

## Gaps and open items

- Undecided by the owner, not designed around: background location; merged Home Services and Beauty day
  (Beauty is switched by the domain chip in the header).
- Undecided: how much of the client's identity a Beauty specialist sees. Confirm before implementation.
- The library has no chat bubble, photo grid, map, chart or date/time picker. These are page-local frames and
  need components before code. Date and time pickers are shown as inputs.
- Job details (`81:12866`, dark `82:53932`) scroll: "Возникла проблема" is below the fold; a scroll indicator and fade mark it.
- The map is an abstract placeholder. Client photos are placeholder images.
- "Offline with last data" (`81:39901`) needs a local cache that the app does not have.
- KK covers Today only; no EN frames. Dark covers the key screens only.
- Not checked: 200% text, 320 dp width, screen reader order, a measured contrast audit.
- Camera and file picker use the system UI and are not drawn.
