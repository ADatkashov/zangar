# ZANGAR Client — navigation map and rules

Architecture: single `MaterialApp` (`lib/app.dart`) with a **state-switch root** (`home:` switches on `SignInPhase`, `_showLoggedOut`, `_showSignIn`, welcome flag) and imperative `Navigator.push` for sub-screens. `HomeShell` holds 4 tabs in an `IndexedStack` (state of each tab preserved). No named routes.

## Root states and Back behaviour (verified by `test/navigation_test.dart`)
| State | System Back / swipe | Mechanism |
|---|---|---|
| Splash (restoring) | ignored/OS | non-interactive |
| Welcome (first run) | OS exit (it is the root) | — |
| Guest/Signed-in shell, tab Home | OS exit (the only exit point) | `PopScope(canPop: _tab == 0)` in `HomeShell` |
| Shell, tab Orders / Profile | → Home tab (state kept) | `HomeShell` PopScope |
| Shell, tab Catalog | → tab it was opened from (`_beforeCatalog`) | `HomeShell` PopScope |
| Any pushed route over the shell | pops that route, tab below untouched | Navigator |
| Modal sheet/dialog (AuthGuard etc.) | closes first, screen below stays | Navigator (modal route) |
| Sign-in pushed (AuthGuard/guest profile) | phone step → pop back to origin; code step → phone step first | `SignInScreen` PopScope |
| Sign-in as root state (from logged-out) | code step → phone step; phone step → guest shell (`onBack`) | `SignInScreen.onBack` |
| Logged-out screen | OS exit (root) | — |

Previous bug: Back on Orders/Profile tab and on root-level sign-in closed the app (`canPop` true / no stack). Fixed centrally in `HomeShell`, `SignInScreen`, `app.dart` — no per-screen hacks.

## Post-auth resume
`AuthGuard.require` shows the reason sheet → pushes sign-in → on success runs the original action (open orders, favourite, checkout). Cancel leaves the user where they were. Tested in `guest_test.dart`.

## Entries from outside
Push tap → `_openFromPush` pushes `OrderHistoryScreen`/`NotificationsScreen` on the root navigator (Back returns to the shell). Deep link `zangar://callback` handled by identity (auth). Duplicate push taps no longer stack identical screens: `pushOnce` (`lib/ui/route_guard.dart`, tested in `test/route_guard_test.dart`) skips a route whose name equals the top route. **Open:** verify push-open when signed out on a device (push tokens are only registered for signed-in sessions).

## Open verification items (tracked per screen in the status matrix, column "Navigation")
- Unsaved-changes warning: DONE for profile edit, review, open dispute, support appeal and the address editor via `UnsavedChangesGuard` (`lib/ui/unsaved_guard.dart`, tested in `test/unsaved_guard_test.dart`; Back/predictive back asks «Выйти без сохранения?», clean forms and iOS swipe-back on untouched forms are unaffected). DECIDED (no guard): checkout steps keep their input in the shared checkout controller, so Back inside the flow loses nothing and a warning per step would be noise; cancel/reschedule are selection forms in bottom sheets, where a swipe-down dismiss is the expected cancel.
- iOS swipe-back: code audit done 2026-12-22 — no `PageRouteBuilder`/custom `pageTransitionsTheme` in `lib/`; all pushes use `MaterialPageRoute` (Cupertino swipe-back on iOS). Only photo viewers use `fullscreenDialog` by design. Guarded dirty forms block the swipe until confirmed (by design). Device check on iOS remains a release-gate item.
- Scroll/filter preservation: tabs live in an `IndexedStack` (`lib/shell/home_shell.dart`) and every detail/search/order screen is a pushed route above them, so the catalog, search and orders keep their scroll position, filters and query when returning (code-level reasoning; not yet device- or test-verified, add a DEV capture check later).
- No duplicate/cyclic routes: checkout → placed → order → back must not re-enter checkout.

### DEV observation (2026-12-22, run 51046740666)
Android Back on the Services tab with no keyboard open returns to the tab the catalog was opened from (here Profile), per `HomeShell` PopScope (Catalog → origin tab; Orders/Profile → Home; Home → exit). Confirmed on a real DEV emulator screenshot; the capture script had pressed Back by mistake.
