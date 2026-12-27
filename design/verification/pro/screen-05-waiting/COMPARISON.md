# Pro screen 5 - Waiting for company connection (state `not_a_specialist`)

Reference: `design/home-services/pro/WhatsApp Image 2026-12-12 at 22.22.26.jpeg`. Headless render 450x800 dp (not a device capture). `01-before-reference-main-overlay` = reference | main | overlay; `04-...` = reference | after | overlay.

## Reference inventory
Full-screen page without app bar or tab bar: lockup (house icon, ZANGAR + Pro pill, Home Services), large illustration (technician with phone, clock, "Компания" building), 2-line title, 2-line body, spinner arc, note, help card pinned to the bottom ("Нужна помощь? / Свяжитесь с поддержкой >").

## Rounds
| Round | Finding | Severity | Action |
|---|---|---|---|
| before (main) | Shell app bar + tab bar around the state; small 26 sp title, tiny pill illustration; extra invite button | blocker | full-screen `ProAccountPage`, shell hides bars (`onFullScreenChanged`) |
| 1 | Lockup too high, illustration short, body wraps differently | major | lockup = shared `ProLockup`, blob 330x250, 24 dp body inset |
| 2 | Body text wider than reference in the headless font, help card pushed off screen | major | body 18 sp, tighter gaps, 50 dp invite button |
| 3 | Dark theme lockup icon low contrast | minor | `emeraldBright` icon in dark |

## Kept deviations
- Illustration: owner artwork (bearded technician, building) is a raster mock that is not in the repo; the three-medallion pictogram (person - clock - company) stays. Layout and size follow the mock.
- "Принять приглашение компании" button is not in the mock: it is the real invite-accept (B13) function; kept as a real control above the help card.
- Spinner is a static arc (a running indicator would stop `pumpAndSettle`).
- Reference 7 ("Аккаунт не привязан к компании", with "Проверить подключение") is the same backend condition (403 `not_a_specialist`); the API cannot tell "waiting for an invitation" from "not linked", so there is one state (this page). Ref 7 recorded as MERGED into 5.

## Navigation
Account pages have no tab/app bar, Back does not close the app mid-flow: support opens as a pushed route and returns; leaving the state restores the shell (`test/account_pages_test.dart`).

## Backend
None.
