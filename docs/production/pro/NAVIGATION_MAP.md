# ZANGAR Pro - navigation map

Architecture: one `MaterialApp` (`lib/app.dart`) with `home` switched by auth phase: Splash -> `SignInScreen` (phone form / OTP page as states) -> `ProShell` (Home, Orders, Schedule, Profile tabs; only the selected tab is built). Detail screens are pushed with `MaterialPageRoute` on the root navigator, so the bottom bar is hidden on them. There is no sidebar in Pro. Deep links: Pro has push only (notification tap).

## Central rules (implemented once, not per screen)
| Rule | Where |
|---|---|
| Back from Orders/Schedule/Profile goes to Home; only Home exits the app | `ProShell` `PopScope` (`lib/shell/pro_shell.dart`) |
| OTP page: Back returns to the phone form (never exits) | `SignInScreen._otpPage` `PopScope` |
| Forms with typed data ask before leaving (stay/leave); programmatic pop after submit is not blocked | `ProUnsavedGuard` / `confirmDiscard` (`lib/ui/pro_kit.dart`): decline, problem, reschedule, estimate editor, estimate line, support request, availability (unsaved switch) |
| Orders keeps segment and filter across tabs; list scroll position kept | `JobsViewMemory` + `PageStorageKey` |
| Profile and Schedule tab scroll offset is kept across tab switches | `PageStorageKey` `KeyedSubtree` per tab in `ProShell` |
| Push tap: queued while signed out, opened once after sign-in, no duplicate notifications screen | `lib/app.dart` `_pendingPush`, `_notificationsOpen` |
| Session expiry / sign-out pops every pushed route | `lib/app.dart` `popUntil(isFirst)` |
| Dialogs and sheets are Navigator routes, so Back closes them first | Flutter default |

## Back graph (Back goes one step left)
```
Splash -> SignIn(phone) -> SignIn(OTP) -> Shell/Home
Shell: Profile/Schedule/Orders -> Home -> exit
Home|Orders -> Job details -> (route / visit / photos / estimate / completion / decline / problem / reschedule)
Profile -> settings, language, support (list -> thread, create request), notifications
Push tap -> Notifications -> Job details
```

## Automated checks (all driving the real `ProShell` / `ProApp` with `FakeApi`; system Back via `handlePopRoute`, route depth via a `NavigatorObserver`, app exit via the mocked `SystemNavigator.pop`)
`test/navigation_test.dart` (tab back chain and single exit, discard dialog stay/leave/clean, programmatic pop not blocked, Orders segment kept), `test/otp_page_test.dart` (OTP back to phone).

`test/navigation_flows_test.dart`:
- `profile sub-screens: each pops one level back to Profile and keeps the tab` - data, specialization, security, company, reviews, disputes, support, help, notifications, language, theme.
- `job details: back pops to Orders; map, problem, reschedule and photos pop one level to the job` - also the in-app arrow, and the photo-kind screen.
- `estimate detail pops back to the job`.
- `unsaved-form guard: problem, reschedule, estimate editor, estimate line` and `unsaved-form guard: support request and availability` - Back asks, Back again closes the question first, typed text survives Stay, Leave pops one level, in-app arrow asks as well.
- `Back closes an open dialog or sheet first, never the screen under it (about, sign-out sheet)`.
- `tabs: Orders segment and scroll survive a pushed job; Profile scroll survives a tab trip`.

`test/navigation_push_test.dart` (`ProApp` + fake auth + `PushService`):
- `push tap opens the feed and its job above the current tab; Back returns to that tab`.
- `a second tap while the feed is open does not stack a duplicate`.
- `a tap while signed out waits and opens once after sign-in; expiry pops every pushed screen`.

## Verified status
| Area | Status |
|---|---|
| Back from every pushed sub-screen listed above pops exactly one level and never exits the app | verified (widget tests) |
| Dialogs / sheets close before their screen | verified for the discard question, About dialog and the sign-out sheet |
| Unsaved-form guard | verified on problem, reschedule, estimate editor, estimate line, support request, availability |
| Push / deep link target above the correct tab, Back returns to the tab, no duplicate, queued while signed out, expiry pops all | verified |
| Profile scroll kept across tabs | verified (bug found and fixed: it reset to the top) |
| Schedule scroll kept across tabs | verified |
| Job-call dialog, photo preview, estimate preview, final report / completion: Back one level, no exit, no duplicate route | verified (widget tests) |

## Deliberate decisions
- Job filter (`JobFilterScreen`) has no unsaved-changes guard on purpose: Back simply drops un-applied chip choices, like any filter sheet; Apply/Reset pop with the result.
- Detail screens are pushed on the root navigator, so there is no per-tab stack: switching tabs is only possible from a tab root, and each tab keeps its own state (segment, scroll) because the shell keeps the selected tab mounted and restores scroll via `PageStorage`.

## Nested screens (`test/navigation_nested_test.dart`, real `ProShell` / `JobScreen` + `FakeApi`, `FakePicker`)
- `Schedule tab: scroll offset survives a trip to another tab` - restored from `PageStorage`; Back from Schedule goes to Home, no exit.
- `job-call dialog` - Back closes only the dialog, the job stays, reopening never stacks a second dialog, Close button works, then Back leaves the job once.
- `photo preview` - Back and Delete leave only the preview, nothing is uploaded, no duplicate route.
- `estimate preview` - Back returns to the editor with the draft intact and sends nothing; the editor then asks before leaving.
- `completion flow` - final report and confirmation pop one level each (Back and the cancel button), Back never completes the job.
Photo preview and estimate preview hold no input of their own, so they need no unsaved-form guard; the draft guard lives on the editor underneath.

## Remaining (device-only or not covered)
- iOS edge-swipe back and Android predictive-back animation: device-only checks, not verifiable in widget tests.
- In-flight photo upload (progress) Back behaviour: the upload runs in the section state, not a route; only the route stack is covered.

## Open items (tracked per section)
Audit of remaining screens (job details sub-flows, availability, photos, map, profile sub-screens), guards for the filter and availability forms, scroll/state memory for Schedule and Profile tabs, iOS swipe-back check on a device, session-expiry and push-queue widget tests.

Profile -> «Настройки приложения» (ref 70, `profile-app-settings`) -> Уведомления / Язык / Тема / О приложении / sign-out sheet.
