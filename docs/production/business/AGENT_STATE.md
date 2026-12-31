# ZANGAR-BUSINESS — agent state

Updated 2026-12-30. Scope: ZANGAR Business app (`apps/zangar_business`) and the backend it needs. Until Design V3.1 is
accepted: audit, backend readiness, tests, architecture and existing defects only; no new mock-ups. No own design system.
Beauty stays off in PROD; no PROD operations without permission.

## Current work

Branch `claude/kind-mayer-uor83j`, draft PR #1107:

- Home: open orders are no longer cut by the 200-row cap; STAFF are filtered before it.
- Home: STAFF notification feed and push (filtered at delivery, no migration) cover only assigned bookings.
- Business: order decisions, team, weekly hours, company profile and dispute replies are hidden from roles the server refuses.

Local evidence: Business `flutter analyze` clean, 368 passed, 209 skipped (capture tests). Home Services full test run
passed. An independent agent review of the diff found three role gaps in the app (fixed) and item 8 below (open).
Nothing deployed or DEV verified.

## Audit backlog (2026-12-30, static reading; verify before fixing)

Defects, in order:

1. Beauty cabinet has no realtime or polling, although Beauty serves `/partner/realtime/events` (with ZANGAR-BEAUTY).
2. Home: estimate approval accepts a changed amount when the client sends no `revision` (needs the Client app owner).
3. Home: VIEWER can read revenue through service stats and analytics; STAFF and VIEWER can read the company profile.
4. Home: a restricted specialist can still be assigned; a deactivated specialist keeps the linked STAFF access.
5. Beauty: no member roles and no member removal (with ZANGAR-BEAUTY and ZANGAR-SECURITY).
6. Home: invite delivery is mock only and the `prod` profile refuses to start with it.
7. App: dark-theme row in order history; payment times in phone time zone; unformatted amounts; countdown does not
   tick; silent refresh failures; Beauty loader can hang on a parsing error; incomplete reviews list without warning.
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

Merge #1107 after green `ci-gate` and review; then backlog items 1, 3, 4 and 7.
