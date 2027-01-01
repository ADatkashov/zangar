# ZANGAR-CLIENT: agent state

Permanent identifier: **ZANGAR-CLIENT** (assigned by the owner 2026-12-30; never changes with task, branch or session).
Area: Flutter client app `apps/zangar_client`, its backend integration and production readiness (Home Services and Beauty).
Start every report with the identifier. Subagents use it as a prefix.

## Boundaries
- ZANGAR-FIGMA accepts V3.1; ZANGAR-FLUTTER-DS owns `packages/zangar_design`; ZANGAR-BEAUTY the Beauty integration;
  ZANGAR-DB the database; ZANGAR-QA test automation. Shared parts change only after coordination.
- Client screens are ported from Figma V3.1 now, without waiting for block acceptance (owner, 2026-12-31). The frames
  may still change; progress and deviations: [V31_PORT.md](V31_PORT.md).
- Beauty is not activated in Production; no production operations without the owner.
- Own branch, one pull request per group of related changes, merge only after required CI and review.

## Current task
Porting Figma V3.1: Notifications, and the account screens moved to the shared V3.1 theme and components.

## Audit 2026-12-30 (main `169f703`, read from code, not run on a device)
Baseline: `flutter analyze --fatal-infos` clean; 550 tests passed, 46 skipped.
Screen and status matrix: `SCREEN_STATUS_MATRIX.md` (46 screens of the V1 references; Beauty screens are in
`docs/beauty/SCREEN_MATRIX.md`). The statuses there were not re-checked by this audit.

### Fixed in batch 1
- Dark theme: selected day/time/filter chips and "after" badges had unreadable white text.
- Addresses answered after sign-out returned to memory and the keystore.
- Beauty: Back during reschedule, review or booking closed an extra screen or lost the confirmation; an open visit did
  not follow a newer status; double tap duplicated reviews; a failed favourite restored a signed-out list.
- Push: a sleeping Beauty service delayed opening a tapped notification and ate the sign-out time of the Home revoke.
- Orders: completed and cancelled tab counts ignored Beauty; history dropped `auto_decline`, `estimate_revised`,
  `dispute_cancelled`.
- Company messages in a dispute were signed "ZANGAR Support".
- Kazakh "бастап" stood before the price; a phone with Kazakh as the second language got Russian.
- A guest using the Inbox shortcut with screens open saw nothing.
- iOS privacy manifest (required-reason API only); Android per-app language list.

### Open, client app
| Item | Note |
|---|---|
| Review lists of services and masters | API exists, no screen |
| Live updates on the orders list and Home for Beauty | only the open visit asks the change feed |
| Masters tab in favourites; unread chat and payment state on order cards | data exists |
| Home and Services clamp text to 120 % | accessibility; needs a layout pass |
| "Add to calendar" is offered on iOS 15-16, where the plugin refuses | |
| Editing an address, the map keeps showing the old place after the point is dropped | the saved address is correct |
| Avatar upload shows no progress and can be started twice | read from code |
| Only the newest 50 notifications are reachable | the server offers `beforeId` |

A screen for a new area needs an owner reference or an accepted V3.1 block.

### Open, other owners
| Item | Owner |
|---|---|
| Account deletion checks Home Services only: Beauty staff, visits and favourites are ignored. Execution is off; must be fixed before it is switched on | ZANGAR-BEAUTY, ZANGAR-SECURITY |
| Beauty push accepts Android only | ZANGAR-BEAUTY |
| Notification feed returns Russian service titles to KK and EN users | Home Services backend |
| Unattached dispute and support photos are never freed (no delete endpoint), so 5 slots per thread can run out | Home Services backend |
| A surname cannot be cleared: the server keeps the old one when the field is absent | Home Services backend |
| Link host, Apple team, APNs, legal texts, store privacy data types | owner |

### Added with batch 2
- The order history shows the customer's own problem photos (full screen on tap). Reference 11 has no such block.
- A long caption in the photo viewer no longer overflows the header.

### Fixed in batch 2
- A reviewed Beauty visit shows the client's own review and whether it is published.
- An open Beauty visit asks `/consumer/realtime/events` every 20 s and reads itself again when something changed.

### Fixed in batch 3
- Contacting support from an order with an empty message created an appeal and reported it as too short.
- A repeat of an appeal whose answer was lost created a duplicate.
- A street typed by hand kept the map point of the previous street.
- An address refused by the 10-address limit closed the form as if saved.
- A dispute refused because one is already open closed the form as if sent.
- Draft photos of a new appeal were discarded on Back without a warning.
- Payment history showed the raw server date.

### Fixed in batch 4
- A profile that failed to load is asked again by the edit screen, which fills its untouched fields.
- Back from a dispute or appeal thread with a typed reply or attached photos asks before discarding.

## Tests
Batch 1 with the problem photos (merged): 561 passed, 46 skipped, CI green on `4b7b589`.
Batch 2: analyze clean, 564 passed, 46 skipped.
Batch 3: analyze clean, 577 passed, 46 skipped.
Batch 4: analyze clean, 578 passed, 46 skipped.
Price revision fix (merged): 578 passed, 46 skipped. V3.1 Profile, Settings and My orders: 581 passed, 46 skipped.
Notifications and the V3.1 theme on the account screens: analyze clean, 582 passed, 46 skipped.
Not checked: devices, emulator and iOS build locally (CI builds both), DEV backend.

## Pull requests
#1108 merged 2026-12-31 (`1d42584`). Batch 2: #1134 merged 2026-12-31 (`53c5155`). Batch 3: #1155 merged
2026-12-31 (`2a88722`). Price revision (the app approved a price without naming the revision it showed): #1166 merged
2026-12-31 (`72312ca`). Batch 4, V3.1 Profile, Settings and My orders: #1174 merged 2026-12-31 (`e91a97b`).
Notifications and the shared V3.1 theme on the account screens: the next PR from the same branch.

Next PR (branch `claude/elegant-ptolemy-rzicjw`, after #1187): work stages and the master's comment on the order,
account restrictions with appeal, legal acceptance recorded at registration, V3.1 support screens and saved addresses. Owner decision
2026-12-31: a Home Services order is completed only after the client approved the final amount; the client already
has estimate approve/reject, the server contract is being agreed with ZANGAR-HOME-SERVICES.

## Next
1. Merge the Notifications and V3.1 theme pull request after CI.
2. My orders on the V3.1 theme, the tab bar once it has keys and wrapped labels, the next frames, the open client items above.
3. DEV verification with the existing login capture workflow.

## 2027-01-01
- #1214 merged (40a18a87): V3.1 theme, home, services, checkout, orders, profile, support, addresses, Beauty visit.
- Next PR: remaining Beauty screens (catalog, filters, salon, time, confirm, reschedule, review, invite). DEV captures pending.
- In progress: sign-in/address/city/system states; dispute on an unfinished order (A1).

## 2027-01-01, 03:20 UTC (supersedes the notes above)
- Merged: #1214, #1237, #1246, #1257 (`13dee840`). The client app is on Figma V3.1 except the items below.
- Tests at #1257: 605 passed, 99 opt-in skipped, repository tests and quality gates passed.
- DEV: sign-in works on V3.1. Captured: orders (run `53074540521`), profile pages (`53075664600`), home
  (`53079675200`). `verify_orders` still expects part of the old texts on that run; #1251 updated the walker.
- Not done: order chat (`packages/zangar_chat`); chat bubble colour decision (design-system owner); one-screen
  checkout with payment and promo; parts of `orders/` and `ui/` on older tokens; second compare rounds where
  `V31_PORT.md` says one; dark, KK and EN comparison; the A1 dispute flow on live DEV; other `verify_*` captures.
