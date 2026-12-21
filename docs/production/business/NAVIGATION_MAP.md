# Business navigation map (2026-12-21)

Architecture: one `MaterialApp`; `home` switches by `BizAuthPhase` (restoring → splash, signedIn → `HomeShell`, else sign-in/onboarding).
Screens open with `Navigator.push(MaterialPageRoute)`; onboarding steps and the OTP step are state-driven inside one route.
Business has no sidebar. Bottom bar = 5 tabs (Home, Orders, Services, Team, Profile); only the selected tab is built (every switch reloads).

## Back rules (central, not per screen)
| Place | System Back / swipe | In-app arrow | Mechanism |
|---|---|---|---|
| Home tab (root) | exits app (only place) | — | `HomeShell` `PopScope(canPop: _tab == 0)` |
| Tabs 1–4 | returns to Home tab | — | `HomeShell` PopScope → `_select(0)` |
| Pushed detail screens (order, incoming, accepted, picker, notifications, disputes…) | pops one route | pops one route | Navigator |
| Onboarding step >0 / OTP step | previous step | previous step | `OnboardingFrame` PopScope → `onBack` |
| Onboarding step while request is in flight | ignored | disabled | `swallowBack` |
| First onboarding/sign-in screen | may leave app | — | no `onBack` |
| Edit forms (specialist, company, service edit) | confirm «discard changes?» when dirty; clean → pop | same (`maybePop`) | `UnsavedChangesGuard` |
| Dialogs / bottom sheets | close first | — | Flutter route |
| Service wizard | confirm (own PopScope) | same | existing |

Programmatic `Navigator.pop()` after a successful save bypasses the guard by design.

## Entry points
- Push notification tap (`app.dart` `_openFromPush`): signed in → `popUntil(first)` then a single `NotificationsScreen` (no stacking on repeated taps); signed out → stored in `_pendingPush`, replayed once after sign-in (`_replayPendingPush`).
- Order flow: Orders → order detail → (accept sheet / decline / reschedule / assign → specialist picker) → back returns to the list; list filter/scroll are rebuilt from server on return (tab-level reload by design).

## Tests
- `test/back_navigation_test.dart` — guard (clean/dirty/stay/leave/dialog back/programmatic pop), OnboardingFrame back/busy/first step.
- `test/home_shell_back_test.dart` — Back from every non-home tab is consumed and returns to Home.
- `test/order_navigation_test.dart` — incoming → bell → back → accept.

## Open items
- Tab scroll/filter state is not preserved across tab switches (only selected tab is built) — accepted product trade-off for fresh data; revisit if owner requests.
- Deep links (non-push) are not implemented in Business yet; only push entry exists.
