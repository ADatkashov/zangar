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
| Edit forms (specialist, company, service edit, complete-order report, estimate edit, decline reason/comment) | confirm «discard changes?» when dirty; clean → pop | same (`maybePop`) | `UnsavedChangesGuard` |
| Dialogs / bottom sheets | close first | — | Flutter route |
| Service wizard | confirm (own PopScope) | same | existing |

Programmatic `Navigator.pop()` after a successful save bypasses the guard by design.

## Entry points
- Push notification tap (`app.dart` `_openFromPush`): signed in → `popUntil(first)` then a single `NotificationsScreen` (no stacking on repeated taps); signed out → stored in `_pendingPush`, replayed once after sign-in (`_replayPendingPush`).
- Order flow: Orders → order detail → (accept sheet / decline / reschedule / assign → specialist picker) → back returns to the list; list filter/scroll are rebuilt from server on return (tab-level reload by design).

## Audit 2026-12-23 (screen inventory)
| Screen | System Back | In-app Back | Unsaved warning | Notes |
|---|---|---|---|---|
| Sign-in / onboarding steps | previous step; first step leaves | previous step | n/a (state-driven, in-flight ignored) | return after auth = `home` swap by `BizAuthPhase`, no stale routes |
| HomeShell tabs | tab 0 exits; tabs 1-4 -> Home | — | n/a | only root exits |
| Order detail, incoming, accepted, history, notifications, disputes, dispute detail, specialist picker, schedule, stats, reviews, queue | pop one route | pop one route | n/a (dispute composer is a live chat input, not a draft form) | no cycles: detail screens never push their parent |
| Reschedule | pop (returns null) | cancel pops | none (choice only) | |
| Decline order | guarded: typed comment or non-default reason asks first | «Отмена» leaves explicitly | yes (added) | gap fixed |
| Estimate edit | guarded: edited fields or added/removed lines ask first | «Отмена» leaves explicitly | yes (added) | gap fixed |
| Complete order, specialist form, company edit, service edit | guarded | guarded | yes | |
| Service wizard | step back, step 0 leaves | `_back` | own PopScope | |
| Dialogs / sheets | close first | — | — | Flutter route |

## Tests
- `test/form_back_guard_test.dart` — estimate editor and decline screen: clean Back leaves, dirty Back asks, stay/leave.
- `test/back_navigation_test.dart` — guard (clean/dirty/stay/leave/dialog back/programmatic pop), OnboardingFrame back/busy/first step.
- `test/home_shell_back_test.dart` — Back from every non-home tab is consumed and returns to Home.
- `test/order_navigation_test.dart` — incoming → bell → back → accept.

## Open items
- Tab scroll/filter state is not preserved across tab switches (only selected tab is built) — accepted product trade-off for fresh data; revisit if owner requests.
- Deep links (non-push) are not implemented in Business yet; only push entry exists.
