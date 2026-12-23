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
- Scroll/filter preservation: DONE (widget test). Tabs live in an `IndexedStack` and every detail/search/order screen is a pushed route above them; verified by `test/navigation_state_test.dart` (group 1): catalog category filter, search text and scroll offset, orders list scroll offset and selected orders tab survive a round trip through Profile/Home. A DEV capture check on a real device remains optional.
- No duplicate/cyclic routes: DONE (widget test, group 5): a double tap on a service card, the favourites button and an order card opens one screen (one Back returns to the origin); checkout → placed → order → Back never re-enters a checkout step.

### DEV observation (2026-12-22, run 51046740666)
Android Back on the Services tab with no keyboard open returns to the tab the catalog was opened from (here Profile), per `HomeShell` PopScope (Catalog → origin tab; Orders/Profile → Home; Home → exit). Confirmed on a real DEV emulator screenshot; the capture script had pressed Back by mistake.

## Test coverage of the completion criteria (`test/navigation_state_test.dart`, run on every CI)
| Criterion | Test (group) |
|---|---|
| Per-tab state kept when switching tabs (catalog filter + search + scroll, orders scroll + selected tab) | 1. `catalog filter and search text, catalog and orders scroll, orders tab survive switching tabs`; `Back from the catalog returns to the tab it came from…` |
| Back from service details / checkout / address / favourites / dispute thread returns to the previous screen with state intact and never exits the app | 2. four tests (catalog→details→checkout→address and back with filter+query kept; catalog→favourites; profile→favourites; orders→order→dispute thread) — each Back asserts that `SystemNavigator.pop` was not called |
| Unsaved-changes warning: review, dispute form, profile edit (clean: silent; dirty: asks, Stay keeps input, Leave closes) | 3. review / dispute form / profile edit tests (the generic guard itself: `test/unsaved_guard_test.dart`) |
| Checkout draft is deliberately not guarded: Back inside the flow shows no dialog and keeps the draft | 3. `checkout draft: deliberately NOT guarded…` and 2. (draft text still shown after Back from the address step) |
| Post-auth resume | 4. guest favourite resumes after sign-in and keeps the catalog query; cancelling the sign-in from the orders guard resumes nothing. Orders-tab resume: `test/guest_test.dart` |
| No duplicate/cyclic screens | 5. double-tap on service card / favourites / order card; checkout→placed→order→Back; `test/route_guard_test.dart` for `pushOnce` |

Gap (not a defect): the address editor and the support appeal are guarded (`UnsavedChangesGuard`) but covered only by the generic guard test, not by a per-screen navigation test.
