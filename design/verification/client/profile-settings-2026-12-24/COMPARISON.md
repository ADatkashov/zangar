# Profile and settings — references of 2026-12-24

Captures: headless render (`test/account_shots_test.dart`), 852x1846 like the references, test data. Not device or DEV captures.

## Before (DEV captures `../dev-2026-12-24/client-profile.png`, `client-settings.png`)
| Severity | Discrepancy |
|---|---|
| blocker | Profile repeated logout, language, theme and security; settings repeated addresses, payments and support |
| blocker | "Refresh session" and "Environment DEV" visible to users |
| significant | No photo, phone or verified mark; no "My reviews"; no confidentiality row |
| significant | Settings bell opened the notification list, not notification management |

## Compare rounds
1. Structure matched; labels lighter than the reference, cards pure white, content about 25 px high.
2. Heavier labels, tinted cards, top spacing corrected. A card shadow visible through the tint was found in the next capture and removed.

## Kept deviations
| Severity | Deviation | Reason |
|---|---|---|
| significant | No wallet card, ZANGAR Plus banner or promo-codes tile (three tiles, not four) | No working feature behind them (BLOCKERS.md) |
| minor | Initials instead of a photo, no red dot in the capture | Real data: no photo uploaded, no unread notifications in the fixture |
| minor | Bottom bar labels and the orders glyph differ | Shared navigation bar of all Client screens, not changed here |
| minor | Theme shows "Системная" | The actual setting of the fixture |
| minor | No status bar | Headless canvas |
| minor | Trash and card glyphs differ slightly | Material icon set |
