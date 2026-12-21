# Pro screen 9 - Deactivated by the company (403 `specialist_deactivated`)

Reference: `design/home-services/pro/WhatsApp Image 2026-12-12 at 22.22.28.jpeg`. Headless render 450x800 dp. Files as in screen 5.

## Reference inventory
Stacked lockup (four-leaf mark above ZANGAR above PRO pill), ID-badge illustration with a red X, 3-line 34 sp title, 3-line body, info card ("Для уточнения причины ..."), support button with headset icon, no bars.

## Rounds
| Round | Finding | Severity | Action |
|---|---|---|---|
| before (main) | Shell app bar + tab bar; 26 sp title; illustration small; small button | blocker | full-screen `ProAccountPage`, `ProStackedLockup`, hide shell bars |
| 1 | Lockup/illustration too large, info card 5 lines | major | smaller lockup, info text 17 sp, blob 330x165 |
| 2 | Re-capture, composition matches to within a few dp | - | done |

## Kept deviations
- Illustration is a pictogram (badge icon + red close), not the mock's drawn card artwork.
- Mark is the shared four-leaf mark; Manrope instead of the mock's sans.

## Navigation
Support is a pushed route (Back returns); no tab/app bar on this account state; test in `test/account_pages_test.dart`.

## Backend
None.
