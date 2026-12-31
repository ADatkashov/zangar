# Audit of the four apps (ZANGAR-FLUTTER-DS, 2026-12-30, main `9cf9db0`)

Read from code by subagent ZANGAR-FLUTTER-DS-AUDIT; the items marked ✔ were checked again by search. Nothing was run
on a device and nothing in `apps/` was changed. No P0 was found. Paths are relative to `apps/zangar_<app>/lib`.

## P1, for the app agents

| App | Finding | Where |
|---|---|---|
| pro, business, control | ✔ Bundled brand fonts are not requested (`bundledFonts: true` only in Client and Pro Beauty) and no app declares them, so a device draws the platform font; Pro also names `'Manrope'` without the package prefix 82 times. Confirm on a device. | each `app.dart` |
| all | ✔ Kazakh Sunday is `Жк` in some tables and `Жс` in others. Needs a native speaker. | `strings*.dart`, `localization/` |
| all | At least 10 copies of tenge grouping, some with a plain space (amount can wrap) and some ungrouped. Replace with `zTenge`. | for example business `ui/finance.dart`, control `ui/directory_screen.dart` |
| client | ✔ Home and Services clamp text to 120 % | `shell/super_home.dart:125`, `verticals/services_hub.dart:32` |
| control | Section state is lost when the window crosses the wide/compact boundary or text size changes (no shared key), without the unsaved-changes question | `shell/control_shell.dart:335,378` |
| control | ✔ Two compact thresholds, 960 and 900: duplicated section header at 900-959 dp | `shell/shell_layout.dart:7`, `ui/section_layout.dart:8` |
| business, pro | A push or deep link pops to root without asking the unsaved-changes guard | business `app.dart:257`, pro `app.dart:250` |
| business, pro, client | Tappable `GestureDetector` without button semantics or a label; one delete target is about 20 dp | business `ui/employee_screen.dart:341`, `ui/dispute_detail_screen.dart:332`; pro `ui/estimate_line_screen.dart:400`; client `orders/order_photos.dart:54` |
| pro | Ordinary text with `TextScaler.noScaling` | `ui/restricted_state.dart` |
| control | No RU/KK/EN key parity test for the whole app | `test/` |

## P2

- Client opens a push without waiting for sign-in (`app.dart:219`); the other apps defer it.
- Control theme button tooltip is not localised (`shell/control_shell.dart:245`); estimate units are shown in Russian in
  all languages (pro `jobs/estimate_line.dart:9-12`).
- Reduced motion is ignored by some animations (client `welcome_screen.dart`, design `checkout/options.dart`).
- Each app copies all `ZangarColors` fields to build its theme.

## Navigation, localization, sharing

- Imperative Navigator in all apps, no named routes. Root shells handle Back; no unexpected exit was found. There is no
  tab history: Back returns to Home.
- Client continues the intended action after sign-in (`auth/auth_guard.dart`); the other apps open a deferred push.
- Localization is Dart maps per app (no ARB). Client has the strictest completeness test.
- Candidates for `zangar_design`, each agreed with the app agents: dates and times, state views (shared ones are barely
  used), status pills, unsaved-changes guard, cards, avatar and rating.
