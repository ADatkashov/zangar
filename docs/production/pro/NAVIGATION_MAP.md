# ZANGAR Pro - navigation map

Architecture: one `MaterialApp` (`lib/app.dart`) with `home` switched by auth phase: Splash -> `SignInScreen` (phone form / OTP page as states) -> `ProShell` (Home, Orders, Schedule, Profile tabs; only the selected tab is built). Detail screens are pushed with `MaterialPageRoute` on the root navigator, so the bottom bar is hidden on them. There is no sidebar in Pro. Deep links: Pro has push only (notification tap).

## Central rules (implemented once, not per screen)
| Rule | Where |
|---|---|
| Back from Orders/Schedule/Profile goes to Home; only Home exits the app | `ProShell` `PopScope` (`lib/shell/pro_shell.dart`) |
| OTP page: Back returns to the phone form (never exits) | `SignInScreen._otpPage` `PopScope` |
| Forms with typed data ask before leaving (stay/leave); programmatic pop after submit is not blocked | `ProUnsavedGuard` / `confirmDiscard` (`lib/ui/pro_kit.dart`): decline, problem, reschedule, estimate editor, estimate line, support request |
| Orders keeps segment and filter across tabs; list scroll position kept | `JobsViewMemory` + `PageStorageKey` |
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

## Automated checks
`test/navigation_test.dart` (tab back chain and single exit, discard dialog stay/leave/clean, programmatic pop not blocked, Orders segment kept), `test/otp_page_test.dart` (OTP back to phone).

## Open items (tracked per section)
Audit of remaining screens (job details sub-flows, availability, photos, map, profile sub-screens), guards for the filter and availability forms, scroll/state memory for Schedule and Profile tabs, iOS swipe-back check on a device, session-expiry and push-queue widget tests.
