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

Branch `claude/kind-mayer-uor83j`, next PR: Home orders list (V3.1 frame `127:141359`, BZ-V3-030). Compared on the
host capture harness (RU light, 512x1024): deciding and assigning moved from list rows into the order. Kept
differences: no Home/Beauty switch (an account has one direction); completed and cancelled orders stay in their own
section; search placeholder is the existing text; fonts, colours and tab bar labels wait for the V3.1 foundations and
the tab screens. Not yet checked: dark, KK and EN captures, DEV, a device.

## Audit backlog (2026-12-30, static reading; verify before fixing)

Defects, in order:

1. Beauty cabinet has no realtime or polling, although Beauty serves `/partner/realtime/events` (with ZANGAR-BEAUTY).
2. Home: estimate approval accepts a changed amount when the client sends no `revision` (needs the Client app owner).
3. Home: VIEWER can see order revenue in team, service and offer statistics. ADR 015 lists finance as payouts,
   commission and requisites, and order prices are visible to every role. Decided 2026-12-31 by ZANGAR-ORCHESTRATOR
   (the owner can overrule): VIEWER does not see revenue in statistics. Not implemented yet.
   `GET /business-onboarding` still returns the whole application to the person who filed it, even after their member
   role is lowered or removed (with ZANGAR-SECURITY).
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

VIEWER revenue (item 3); then the remaining V3.1 Business screens: order states (BZ-V3-032 to 058), Today, schedule,
team, services, finance.
