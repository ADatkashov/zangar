# Pro screen 6 - Master linked to the company (success page)

Reference: `design/home-services/pro/WhatsApp Image 2026-12-12 at 22.22.27.jpeg`. Headless render 450x800 dp. `01` = reference | main | overlay, `04` = reference | after | overlay. Dark theme layout is covered by `test/account_pages_test.dart` (320 dp, 200 % text, dark, no overflow); no dark capture of this screen was taken.

## Reference inventory
Wordmark lockup (ZANGAR + Pro pill, Home Services), handshake medallion with a check badge and sparks, 2-line 34 sp title, 3-line body, white company card (building tile, name, verified row), full-width green "Перейти в приложение ->" button, no bars.

## Rounds
| Round | Finding | Severity | Action |
|---|---|---|---|
| before (main) | Shell app bar + tab bar; 26 sp title; small medallion; small card; button 54 dp | blocker | `ProAccountPage` + `ProWordmarkLockup`, shell hides bars while the success page shows |
| 1 | Content ~18 dp high; card ~30 dp short | minor | `topInset: 14`, card tile 60 dp, name 20 sp |
| 2 | Re-capture: composition within a few dp | - | done |

## Kept deviations
- Illustration: handshake icon in a circle with a check badge, not the mock's drawn clasped-hands artwork and sparks.
- The mock's "Проверенная компания" row is replaced by "Компания подключена": `GET /pro/me` has no company-verification field, so no invented claim. Company name is real (`partnerName`); the mock's "ДомСервис" is a sample.
- Manrope instead of the mock's sans.

## Navigation
Shown once after the invite is accepted; "continue" returns the app bar and tab bar (`account_pages_test`). The page cannot be reopened by Back; Back at this root exits only per OS rules like Home.

## Backend
None.
