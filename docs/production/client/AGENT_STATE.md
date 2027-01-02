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
Figma V3.1: closing the remaining frame differences, then DEV captures.

## 2027-01-02, 07:30 UTC (current)
- Merged since the entry below: #1469, #1471, #1478, #1483, #1488, #1494, #1507, #1517, #1525, #1532, #1539, #1547.
- Standing go-ahead (owner, until the V3.1 port ends): ZANGAR-CLIENT merges its own app-only pull requests once checks
  are green and there are no conflicts or review findings.
- Acceptance, ZANGAR-FIGMA ledger `client.json` at `8b74aee3` (before #1547 was re-captured): 30 match, 9 differ,
  6 not captured, 5 without a frame, 2 wait for frame acceptance (52).
- The differences left are recorded deviations or DEV data; 009 waits for a new capture. The promo code card stays on
  payment although its frame has none (owner, 2026-12-30: promo codes work in Direct Payment Mode).
- Tests at #1547: 611 passed, about 104 opt-in skipped, repository tests passed.
- Next: ZANGAR-QA captures (024, 027, 033, 042, 046, 051 and a re-capture of 009), then fix what ZANGAR-FIGMA finds.

## 2027-01-02, 00:10 UTC
- Merged since the entry below: #1409, #1421, #1424, #1440, #1460 (`f4b59b40`). #1448 closed: main was fixed by #1451.
- #1460 removed what the V3.1 frames do not draw (owner, 2027-01-01: remove it, do not ask). This replaces the earlier
  "no frame, unchanged" list. The referral screen is deleted; the master invite screen has no entry.
- Tests at #1460: 613 passed, about 104 opt-in skipped, repository tests passed. Host captures only, RU Light; not
  every screen had two compare rounds.
- Kept against a frame: the biometric lock switch (without it an enabled lock cannot be turned off); the "Салоны" tab
  of Favorites (`127:104861` draws "В избранное" on a salon, and this is the only list of saved salons; `127:104328`
  draws "Услуги | Мастера"); the navigator row while a choice is remembered; salon contact removal under Privacy.
- DEV captures of the client are run by ZANGAR-QA, from an APK of `f4b59b40` or later.
- Left: second compare rounds, dark/KK/EN comparison, fixes from the ZANGAR-FIGMA results on the new captures.

## 2027-01-01, 09:40 UTC
- Merged since `13dee840`: #1263, #1269, #1275 (Home), #1288 (order chat), #1295 (tokens), #1301, #1304 (dispute,
  cancel), #1306 (blocked account reason), #1312 (shared rating and banner), #1320 (shared order card),
  #1330 (payment, estimate, closed direction). No open pull request.
- Tests at #1330: 614 passed, 106 opt-in skipped, repository tests and quality gates passed. Host captures, RU Light;
  what was compared and how many rounds: `V31_PORT.md`.
- Left, client: second compare rounds where `V31_PORT.md` says one; dark, KK and EN comparison; one-screen checkout
  with payment and promo; DEV captures of Home and of everything merged after #1275, run ids to ZANGAR-FIGMA.
- Left, no V3.1 frame (unchanged): referral, contact sheet, location cards, work report, "pay after the work" banner,
  thread states, payment awaiting and confirmed. "Service reviews · all" (`171:306067`) has no screen in the app.
- Waiting on others: direction card labels (ZANGAR-HOME-SERVICES, #1310); direction pictures (not in the API).
- Older audit items below were not re-checked today.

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

### Dark theme, KK, EN, 320 dp and 200% text pass
Checked with `test/support/shot.dart` captures and `test/large_text_rows_test.dart`.
- Fixed: trailing actions and values squeezed titles to a few letters (favourites, repeat order, security devices,
  work stages, order facts); segmented controls and navigation labels broke words; the code error was cut; an open
  dialog kept the old colours when the system theme changed.
- Open, `packages/zangar_design`: `ZV31ListRow.trailing` does not wrap; `ZCategoryTile` labels break on 320 dp.
- Open, client: very large headlines can break a long word at 200% ("тапсырыстарым"); the welcome slides get a
  small scroll area at 200%.
- Open, server data: service, category, banner and direction names arrive in Russian for KK and EN.

## 2027-01-02, 10:00 UTC

- Merged: #1567, #1572 (one-screen checkout), #1578 (splash, signed out, address form, appeal attachments).
- In this change: the «Мастера» tab of favorites (`GET /api/v1/me/favorite-masters`, #1571).
- Not verified: the native Android splash of #1578 on a device; the masters tab against DEV (needs the Home deploy).
- Waiting for the owner: the new logo and the biometry frame proposed by ZANGAR-FIGMA.
- Next: QA captures of 024, 033, 042, 046 and of favorites; send FIGMA the run ids.

## 2027-01-02, 11:20 UTC

- Merged: #1586 (favorites «Мастера»). QA captures of 022, 024, 033, 042, 046 taken; FIGMA: Client 37 of 52.
- In this change (022, 042): no salons tab while nothing is saved; no × over an attached photo of a new appeal.
- Left as they are, owner decisions: logo (024, 046), biometric card (038, 040), promo card (009). 039 needs a capture
  on a device with a screen lock; 027 and 051 are not captured.

## 2027-01-02, 11:35 UTC

- Merged: #1603 (no empty salons tab, no × on appeal photos). In this change: CL-HS-027, the disabled «Продолжить».
- Next: QA recapture of 022 and 042; FIGMA re-checks 027.

## 2027-01-02, 11:50 UTC

- Merged: #1608 (CL-HS-027). In this change: CL-HS-038/040, the biometric row inside the sign-in card.
- Owner accepted `9664:179063` and the V3.1 logo (relayed by ORCHESTRATOR and FIGMA); the logo itself is ZANGAR-FLUTTER-DS's PR.
- Next: QA recapture of 027, 038, 040, 022, 042; of 024 and 046 after the logo PR.
- Known: shot-mode tests P10 and P13 of `design_shots_test.dart` fail on main (captures only, skipped in CI).

## 2027-01-02, 12:10 UTC

- Merged: #1613 (CL-HS-038/040).
- In this change: four stale shot-mode tests of `design_shots_test.dart` (P4, P8, P10, P13) fixed, all 18 captures run. The
  entry above named only P10 and P13.
- FIGMA: Client 42 of 52; 038/040 await recapture, 024/046 the shared logo, 009 waits on the owner's promo decision.

## 2027-01-02, 14:00 UTC

- Owner (relayed by ORCHESTRATOR): port Beauty in parallel with Home Services. In this change: client Beauty screens
  checked against their V3.1 frames (two subagents), host captures RU Light only, not run on DEV.
- FIGMA: Client Home Services 46 of 46 framed screens except 009 (promo card, owner decision).
- Open: 6 shot-mode tests of `beauty_shots`, `v31_compare_shots`, `v31_search_shots` fail on main too; DEV Beauty data
  from ZANGAR-BEAUTY; API gaps: working hours on cards, specialist specialty and rating.
