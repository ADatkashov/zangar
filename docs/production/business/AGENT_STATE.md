# ZANGAR-BUSINESS — agent state

Updated 2026-12-31. Scope: ZANGAR Business app (`apps/zangar_business`) and the backend it needs. On 2026-12-31 the
owner told this session to port the Figma V3.1 screens now, without waiting for acceptance (replaces the earlier
condition). Frames may still change. No own design system (tokens, fonts and shared components: ZANGAR-FLUTTER-DS);
not the new logo. Beauty stays off in PROD; no PROD operations without permission. Merge slots come from
ZANGAR-ORCHESTRATOR.

## Current work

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

033 and 034 (confirmed without a specialist, assigned) are ported: the map opens from the address row; work stages,
photos, the estimate and history, which the mocks do not draw, stay reachable. Host captures RU light only.

Not ported yet (RU frames BZ-V3): 031, 035-039, 050-058, 200-205 (orders); 040-048 (accept and assign); 020, 025;
060-069 (schedule); 070-081 (team); 090-107, 206-207 (services); 110-134 (hub, finance, disputes, reviews, profile);
140-176 (salon); 180-191, 208-209 (states); 001-013 (sign-in, registration).

DEV gaps passed on by ZANGAR-HOME-SERVICES (2026-12-31), open: partner invitations and member roles (a company cannot
add staff); service KK/EN content, image and specialist links; partner verifications; support chat is not connected;
events `reschedule_requested` and `problem_reported` show a generic label. Completion answering
409 `estimate_required` says that the customer must approve the estimate first (owner's decision, 2026-12-31).

Requested by ZANGAR-BEAUTY (after #1183 is on DEV): final price for `priceType=from`, specialists of a service, feed
texts for price_accept/price_decline, check that the membership probe does not read 403 feature_disabled as "not a
member".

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

- V3.1 frames are not accepted and may change.
- DEV and device verification not run in this session.

## Next

The remaining V3.1 Business screens: order states (BZ-V3-032 to 058), Today, schedule,
team, services, finance.
