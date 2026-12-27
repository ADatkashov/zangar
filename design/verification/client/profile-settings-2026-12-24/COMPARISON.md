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

## DEV verification (2026-12-24)
Image `sha256:ad948159…` (main bc3181d9): DB run 51649955666 (V79 and grants), deploy run 51650487208, APK run 51648842879. Captures in `dev/`, synthetic DEV account.
- Profile run 51651496109: profile (light and dark) with the Keycloak-verified phone, unread dot, my reviews with real data, favourites, addresses, payment methods.
- Settings run 51652722767: settings, notifications (push and marketing), privacy, language; Android Back from settings landed on the profile.
- Account runs 51653909120 and 51655141419: theme captured; the emulator died both times when the tour went on to active devices.

Second round, same day:
- Home Services DEV smoke 51663431622 (temporary users, real storage): deletion refused with an active order; own reviews and verified phone; avatar upload, byte-identical read-back and removal; deletion request, repeat, cancel.
- Sessions run 51663434643: active devices, security hub, passkeys, sign-out dialog. Active devices showed a Keycloak internal id instead of the app name; fixed in the server (no capture here because it lists IP addresses).

Photo through the UI, run 51722473825 (APK 51668964393, 2026-12-25): picked in the system picker, shown on the profile, removed (`dev/client-photo-*.png`). The photo sheet was stretched to half the screen with empty space; fixed (card takes the height of its rows).

Still not verified: the execution of a deletion (switched off, including disabling the Keycloak user). Verification is on the CI emulator, not on a physical phone.
