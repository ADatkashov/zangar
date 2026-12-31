# ZANGAR-CLIENT: agent state

Permanent identifier: **ZANGAR-CLIENT** (assigned by the owner 2026-12-30; never changes with task, branch or session).
Area: Flutter client app `apps/zangar_client`, its backend integration and production readiness (Home Services and Beauty).
Start every report with the identifier. Subagents use it as a prefix.

## Boundaries
- ZANGAR-FIGMA accepts V3.1; ZANGAR-FLUTTER-DS owns `packages/zangar_design`; ZANGAR-BEAUTY the Beauty integration;
  ZANGAR-DB the database; ZANGAR-QA test automation. Shared parts change only after coordination.
- No V3.1 screen is ported before the block is accepted and the owner permits the port (none is accepted yet,
  `docs/design-system/ZANGAR-FLUTTER-DS.md` in PR #1104).
- Beauty is not activated in Production; no production operations without the owner.
- Own branch, one pull request per group of related changes, merge only after required CI and review.

## Current task
Fix the defects found by the audit of 2026-12-30: batch 1 and the problem photos of batch 2 (branch `claude/elegant-ptolemy-rzicjw`).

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
| Own Beauty review | `ClientBeautyApi.review()` is never called |
| Live updates for Beauty | `beautyConsumerRealtimeEvents` unused |
| Masters tab in favourites; unread chat and payment state on order cards | data exists |
| Home and Services clamp text to 120 % | accessibility; needs a layout pass |
| "Add to calendar" is offered on iOS 15-16, where the plugin refuses | |

A screen for a new area needs an owner reference or an accepted V3.1 block.

### Open, other owners
| Item | Owner |
|---|---|
| Account deletion checks Home Services only: Beauty staff, visits and favourites are ignored. Execution is off; must be fixed before it is switched on | ZANGAR-BEAUTY, ZANGAR-SECURITY |
| Beauty push accepts Android only | ZANGAR-BEAUTY |
| Notification feed returns Russian service titles to KK and EN users | Home Services backend |
| Link host, Apple team, APNs, legal texts, store privacy data types | owner |

### Added with batch 2
- The order history shows the customer's own problem photos (full screen on tap). Reference 11 has no such block.
- A long caption in the photo viewer no longer overflows the header.

## Tests
Batch 1: analyze clean; after the review fix 558 passed, 46 skipped.
With the problem photos, before merging the newer main: 561 passed, 46 skipped.
Not checked: devices, emulator and iOS build locally (CI builds both), DEV backend.

## Pull requests
Batch 1: #1108. PR #1094 (marketing) edits some of the same client files.

## Next
1. Merge batch 1 after CI and review.
2. Own Beauty review, Beauty live updates (no new full screen needed).
3. Review the areas the audit did not cover: disputes and support, chat, payments, profile screens.
4. DEV verification with the existing login capture workflow after merge.
