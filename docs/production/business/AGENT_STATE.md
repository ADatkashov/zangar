# ZANGAR-BUSINESS — agent state

Updated 2026-12-31. Scope: ZANGAR Business app (`apps/zangar_business`) and the backend it needs. Until Design V3.1 is
accepted: audit, backend readiness, tests, architecture and existing defects only; no new mock-ups. No own design system.
Beauty stays off in PROD; no PROD operations without permission.

## Current work

Merged: #1107 (`5230c91`) - open orders survive the list cap; role limits for STAFF and VIEWER.

Branch `claude/kind-mayer-uor83j`, next PR - app defects from backlog item 7:

- the order decision countdown ticks every second (queue and incoming order);
- a Beauty answer the app cannot read ends in an error state instead of an endless skeleton;
- unread reviews and failed refreshes are reported on both review screens;
- completed rows of the order history use dark-theme surfaces;
- estimate and finance amounts are grouped like other prices.

Local evidence: Business `flutter analyze` clean, 371 passed, 209 skipped (capture tests). Nothing DEV or device verified.

## Audit backlog (2026-12-30, static reading; verify before fixing)

Defects, in order:

1. Beauty cabinet has no realtime or polling, although Beauty serves `/partner/realtime/events` (with ZANGAR-BEAUTY).
2. Home: estimate approval accepts a changed amount when the client sends no `revision` (needs the Client app owner).
3. Home: VIEWER can read revenue through service stats and analytics; STAFF and VIEWER can read the company profile.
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

- V3.1 not accepted: no screen redesign.
- DEV and device verification not run in this session.

## Next

Merge the app-defect PR after green `ci-gate` and review; then backlog items 3, 4 and 1.
