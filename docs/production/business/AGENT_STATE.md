# ZANGAR-BUSINESS — agent state

Updated 2027-01-02. Scope: ZANGAR Business app (`apps/zangar_business`) and the backend it needs. On 2026-12-31 the
owner told this session to port the Figma V3.1 screens now, without waiting for acceptance (replaces the earlier
condition). Frames may still change. No own design system (tokens, fonts and shared components: ZANGAR-FLUTTER-DS);
not the new logo. Beauty stays off in PROD; no PROD operations without permission. Merge slots come from
ZANGAR-ORCHESTRATOR.

## Current work

2027-01-02 (fifth batch): BZ-V3-098 ends at the active switch as drawn; the stored included lines, hours, type, master
name, visit fee and add-ons are saved back unchanged and can no longer be edited on an existing service. The ZANGAR
Pro switch on add-employee is removed too: per BZ-V3-071/076 the account is linked by a ZANGAR administrator (Control,
`PUT /control/partners/{id}/specialists/{specialistId}/account`); BZ-V3-077 only resends a pending invitation.

2027-01-02 (fourth batch): BZ-V3-094/096 follow the frames: «от»/«Фиксированная» choice (fixed is written with
`PUT /partner/services/{id}/content` after the create, carrying the included lines), no price hint, no visit-fee row
in the wizard (still editable on the service), review shows only the drawn rows. DEV recapture pending. Open: BZ-V3
027 needs a DEV order with work photos for its capture.

2027-01-02 (third batch): run 53280816307 (27 frames) compared by ZANGAR-FIGMA; team, service, decline, reschedule and
hub differences fixed (recapture pending). Kept although not drawn: «Имя мастера» (server requires it), the ZANGAR Pro
invite switch on add-employee (only way to invite), the other edit-service fields (no other screen changes them). The
decline notice drops «заказ будет передан другим компаниям»: the server does not do that. The hub's review figures cost
one request per completed order; an aggregate endpoint would remove it. Open: company logo upload has no endpoint.

2027-01-02 (later): merged #1549–#1583 (Today per frame, the further-screens capture sweep: `verify_new_screens` with
role business). Run 53277751725 captured 047, 052, 053, 055, 056, 058 and 119; ZANGAR-FIGMA's differences on 047, 053,
055, 056, 058 and 119 are fixed by removing what the frames do not draw (recapture pending). Kept deviations: 056 keeps
the label «Причина завершения», because the server always requires the reason while the frame's label says it is for
orders without photos or estimate; 047 keeps «Заменить мастера» instead of a declined first name. Team and service
screens are being recaptured; new-order frames need a free DEV slot for the fixture specialist.

2027-01-02, Home Services V3.1: merged #1477, #1485 (DEV capture fixes), #1519, #1522, #1528, #1531, #1536, #1544.
Screens, elements and lists without a frame are removed (owner rule): the today summary screen, quick actions, the
«Дальше» list, the team «…» menu and the unread dot (the list is now read only by «Прочитать все»). DEV captures sent
to ZANGAR-FIGMA: 53252723935 and 53262671882 (tour), 53253922267 and 53261715745 (registration), 53259968595
(notifications). ZANGAR-FIGMA counted 15 of 69 matching before the 53262671882 tour was compared. The onboarding
capture run reports failure on the transient welcome frames and Control moderation on the emulator; the other frames
are captured. Open: compare results for 53262671882; uncaptured frames; logo change has no endpoint; the DEV company
profile looks empty on capture (cause not checked); «Открыть спор» stays on an order in work although frame 035 does not draw it
(a company could not open a dispute otherwise).

2027-01-01, priority (owner, through ZANGAR-ORCHESTRATOR): finish the Home Services V3.1 port; Beauty screens wait.
Until the port ends the owner lets this session merge its own PRs that change only the Business app, when checks are
green and there are no conflicts or findings.

Merged: #1392 (`198a6c69`) - splash, sign-in and SMS code on V3.1 (BZ-HS-001..003). In the follow-up PR:
registration and application status (BZ-HS-004..010). Host captures only; not checked on DEV.

Next: DEV captures (send run ids to ZANGAR-FIGMA); ZANGAR-FIGMA differences 016, 024, 047, 052, 053, 063, 065
(PR #1374); 42 frames ZANGAR-QA lists as not captured.

Merged: #1234 (`bd273797`) - the Business app on V3.1. In the follow-up PR: in-progress dispute, company price
proposal, specialist days off, states 180-191. Nothing of this is checked on DEV yet.

Specialist days off (2027-01-01, local commit, server #1242): a section on the Home Services specialist profile lists,
adds and removes whole days off (read `SCHEDULE_READ`, change `SCHEDULE_WRITE`). No V3.1 frame was compared for it: it
is composed from the shared team pieces. Host tests and capture only; not checked on DEV or a device.

Merged: #1107 (`5230c91`) - open orders survive the list cap; role limits for STAFF and VIEWER. #1121 (`2271fab`) - app
defects: ticking countdown, Beauty loader, partial reviews, dark history rows, grouped amounts.

#1136 (`c04c753`) - STAFF and VIEWER no longer receive legal and contact details.

#1161 (`a515985`) - Home orders list in the V3.1 layout (frame `127:141359`, BZ-V3-030), compared on the host capture
harness (RU light, 512x1024). Kept differences: no Home/Beauty switch; completed and cancelled orders in their own
section; existing search placeholder; fonts, colours and tab bar labels wait for the V3.1 foundations (#1160) and the
tab screens - move this screen onto the shared theme once #1160 is in. Dark checked on the same harness. Not checked: KK and EN captures, DEV,
a device.

#1168 (`6161e93`) - VIEWER no longer sees order revenue in team statistics and service analytics (two allowlisted
contract changes, expiring 2027-01-31).

#1176 (`93ddc20`) - new-order decision screen in V3.1 (BZ-V3-032) on the shared V3.1 work theme; the app uses the fonts
bundled with `zangar_design`. Host captures RU light and dark only; not yet checked on DEV or a device. The orders
list and all other screens still use the old theme.

Current task (ORCHESTRATOR, 2026-12-31): finish the Business app on DEV - all screens on V3.1, flows verified against
the DEV backend with screenshots; no PROD or store work.

#1195 (`19a1a728`) - 033/034 on V3.1 and the estimate-required message.

V3.1 port PR (2027-01-01): the app theme and work tab bar, both shells. Home Services: 020, 025, 030-058 (037 partly:
the payment card is shared), 060-069, 070-081, 090-107 (092, 094, 103 partly: contract), 110-133 (131, 133 partly).
Salon: 140-176 (164, 169, 171, 172 partly) and the final amount of a "from" price; completion never waits for the
client. Evidence: widget tests and host captures, mostly RU light. Most frames had one comparison round, not two;
dark, KK and EN were barely looked at; nothing from this port is checked on DEV or a device yet.

Not ported: 134 (`packages/zangar_push`), 200-209, 001-013 (shared sign-in), HS dispute A1 (server #1225 is
on main).

Next: DEV captures from the merged APK (`dev-app-login-capture.yml`, business), fix what the walker and the captures
show, second comparison round per screen, then the remaining frames and A1.

DEV gaps passed on by ZANGAR-HOME-SERVICES (2026-12-31), open: partner invitations and member roles (a company cannot
add staff); service KK/EN content, image and specialist links; partner verifications; support chat is not connected;
events `reschedule_requested` and `problem_reported` show a generic label. Completion answering
409 `estimate_required` says that the customer must approve the estimate first (owner's decision, 2026-12-31).

Requested by ZANGAR-BEAUTY (after #1183 is on DEV): final price for `priceType=from`, specialists of a service, feed
texts for price_accept/price_decline, check that the membership probe does not read 403 feature_disabled as "not a
member".

## States (BZ-V3-180 to 191, 2027-01-01)

Home Services states use the shared `ZV31State` / `ZV31Skeleton` through `lib/ui/biz_states.dart`. Evidence:
`test/states_capture_test.dart` (host captures, RU light only, two comparison rounds against section `127:144485`);
`flutter analyze` and `flutter test` pass. Not checked: dark, KK, EN captures, DEV, a device.

Deviations:
- All frames: a glyph in a circle instead of the 3D illustration (no assets in the app or design package).
- 180: the counters, today's section and quick actions stay under or over the state.
- 181: title stays «Заявок пока нет»: the DEV walker (`scripts/dev-login-capture.py`) matches it. Pull down reloads.
- 182, 183: search and all filter chips stay.
- 187: on the Orders list and Today only; no «Действия недоступны», because actions are not blocked offline. The time
  is when the app last read the list.
- 188: only where the server answers 403 (payments hub and payment settings, marketing), in the words of that screen.
- 189: the text asks to contact support; there is no support action for an unlinked account. «Выйти» is on Orders only.
- 190: banner above the order headline, on the order card after a refused action; no «Открыть заказ» (already there).
- 191: only the first load of the company application.

Not ported: the Beauty cabinet keeps its own states; section loads inside a screen keep their small skeletons.

## Audit backlog (2026-12-30, static reading; verify before fixing)

Defects, in order:

1. Beauty cabinet has no realtime or polling, although Beauty serves `/partner/realtime/events` (with ZANGAR-BEAUTY).
2. Home: estimate approval accepts a changed amount when the client sends no `revision` (needs the Client app owner).
3. Home: VIEWER revenue in statistics is hidden (decided 2026-12-31 by ZANGAR-ORCHESTRATOR; the owner can
   overrule). `GET /business-onboarding` still returns the whole application to the person who filed it, even after
   their member role is lowered or removed (with ZANGAR-SECURITY).
4. Home: a restricted specialist can still be assigned; a deactivated specialist keeps the linked STAFF access.
5. Beauty: no member roles and no member removal (with ZANGAR-BEAUTY and ZANGAR-SECURITY).
6. Home: invite delivery is mock only and the `prod` profile refuses to start with it.
7. App: payment times are shown in the phone time zone (payments files belong to #1094; after it merges). Silent
   refresh failures on screens other than reviews are not yet checked.
8. Home: a STAFF member assigned to a booking can see its earlier notification events as already read (one event-id cursor).
9. Service creation has no idempotency key. The Pro job list has the same cap ordering as the fixed partner list.

Missing processes (no backend or no UI): branches, client base, chat with clients, payouts, campaigns, review replies,
member invitation UI for managers/staff/viewers, workload planning; Beauty disputes.

## Coordination

- #1094 (ZANGAR-GROWTH) edits Business marketing, payments, `profile_screen.dart` and Beauty booking files; keep clear.
- Home migration versions V106-V120 are claimed by #1094 and #1102; a new one here would start at V121 and merge after them.
- #1104 (ZANGAR-FLUTTER-DS) prepares the shared Flutter foundation for V3.1.

## Blockers

- DEV onboarding capture: registration screens 004-006 captured (run 53196773001); 007-010 not yet.

## Team statistics (BZ-V3-078, 2027-01-01)

Rebuilt to the frame on the user's rule that what has no frame is removed: no custom period, refresh button, popular
services or busy/free/inactive summary. Orders are counted from the company's order list (cancelled and declined left
out) and are not shown when the list is at its 200 cap. Compared with the frame from a host capture; no DEV capture yet.

## Screens brought to their frames (2027-01-01)

Team statistics (#1446), in-work status chip (#1447), company edit (#1449), team busy calendar (#1451), order under way
(#1458). Compared from host captures only; not yet captured on DEV.

Kept although no frame draws it, as there is no other way in: «Открыть спор» on an order without a declined extra, the
customer's comment and photos row, the calendar's month view. Not built for lack of an endpoint: changing the logo of an
approved company. The company description can no longer be edited after onboarding.

## Next

- DEV capture of the rebuilt screens and of registration 007-010 (the capture stops on the company profile step).
- Remaining frames that are not captured yet.

## V3.1: no master name, no DEV consent line

The new-service wizard no longer asks for a master name (BZ-V3-093 draws none). The server now accepts a new service
without one and shows the company's name; editing keeps the stored name. The «Тестовое согласие DEV…» line is gone from
registration (BZ-V3-004).

Recorded deviations: «Войти с Passkey» on sign-in (not on BZ-V3-002; passkeys are on the design's security screen and
could not be used without it); the country selector of the shared phone field; «Перенести» on an order in progress
(BZ-V3-024; the server reschedules only before work starts); «Условия»/«Конфиденциальность» links show only where policy
URLs are configured (none on DEV).

## Beauty salon screens on V3.1 (2027-01-02)

- Merged: Today, Records, Schedule (BZ-V3-140, 142-144, 146-149, 176), #1648.
- Booking card and dialogs (150-158), team, services, salon, money and settings (159-175, 132). Compared with
  host captures and fake data, light theme only; nothing on DEV.
- Removed for lack of a mock: reschedule of a pending request, the payment amount input (the server accepts only
  the payment's own amount), finance periods, counts and method totals, analytics extras.
- Kept although not drawn: service photos row (the only way to add photos), promo codes row, changing the master of
  an assigned visit from the master row, final-amount states, invite validity/revoke/unlink.
- Server gaps: salon gallery (169, 170), city change, confirmed/assigned timestamps (151), partner support request
  (171), specialist name in notifications (175).
