# Design source: Stitch

Stitch project **ZANGAR • Home Services MVP**, id `16529255032409221974` (`projects/16529255032409221974`), design system `assets/2058124550781959760` "ZANGAR Home Services" (light, Manrope headlines / Public Sans body, radius 12, indigo seed `#3730A3`).
The three existing "KUNDE Super App Design System" projects in the same Stitch account were not touched.

| # | Screen | Stitch screen id | Flutter |
|---|---|---|---|
| 1 | Start ("Войти") | `77b6af7c3cd4490da65d69c102d6255d` | `ui/sign_in_screen.dart` |
| 2 | Home, services in Almaty | `78e06d26ec1943ceaf4c0f3ed72290da` | `ui/home_tab.dart`, `ui/home_shell.dart` |
| 3 | Service card | `5d6b77e2725b4e14824c54c17e08f126` | `ui/service_screen.dart` |
| 4 | Date, time, address | `e01c34fd498944dc8ca4296597c28853` | `ui/schedule_screen.dart` |
| 5 | Review before sending | `3d7eb57d5b6140edaa17a323838d84a2` | `ui/review_screen.dart` |
| 6 | Status: awaiting confirmation | `7f1bdbcf1e804e64a680bfc4c17258cc` | `ui/status_screen.dart` |
| 7 | Status: confirmed | `26eed57b6e4a4f0dbb2f8092c69e3f8d` | `ui/status_screen.dart` |
| 8 | System states (loading / empty / error / busy slot / waking) | `ea1f1cdd7dca4410a8561e6b1ff69168` | `ui/async_view.dart`, `ui/components.dart` |
| 9 | ZANGAR Business: incoming request ("Подтвердить" / "Отклонить") | `fc17b68baee14027af5543f85310958e` | **not implemented** (no Business app, no API); mock-up only |

All screens were generated, and their HTML/screenshots read, through the Stitch MCP (`list_screens`, `download_file`). Nothing was copied by hand. The HTML was used as a spec (structure, copy, spacing); no HTML or screenshot is embedded in the app.

## What was deliberately different from the mock-ups
- **Brand colours**: Stitch normalised the seed to a lighter indigo (`#5a55c7`). The app uses the requested deep indigo `#3730A3`, warm background `#FAF7F2`, graphite `#2B2D33` (`ui/theme.dart`).
- **Fonts**: the app uses the platform font (Roboto on Android). Manrope/Public Sans are not bundled yet (font files need a licence/asset decision; no network font loading at runtime).
- **Photos**: the mock-ups show generated portraits. The app does not bundle or hot-link them. Master photos come from the backend `photoUrl`; without one an initials avatar is shown. A real photo set is an open asset task.
- **Cancel request / Call master**: shown in mock-ups 6 and 7, not implemented: the contract has no cancel endpoint and no master phone (see `booking-contract-gap.md`).
- **Language switcher**: RU/KK/EN is on the start screen; the choice is kept in memory only (not persisted yet).

## Screenshots
`docs/screens/{regular,compact}-*.png`: 360x800 and 320x568 dp, Roboto + Material Icons. **They use test data from `FakeBackend`** (layout review only); the real build shows the "not connected" state because no booking API exists. Regenerate: see the header of `test/screenshots_test.dart`. The tenge sign may render as a placeholder in these PNGs because the Roboto build in the Flutter cache lacks the glyph; on a device the system fallback font draws it.
