# Hardcode audit: ZANGAR Control (`apps/zangar_control`, including `bff/`)

Behaviour, API contracts, visible texts and pixel output are unchanged.

## Found
| Category | Finding |
|---|---|
| Colours | Control violet `0xFF7939E4` repeated 84 times, green `0xFF2FA46E` 14, amber `0xFFF59E0B` 17, sign-in violet `0xFF7226D9` 6. |
| Timeouts | 27 copies of the 15/20/30/100 s client deadlines in the API classes and the web session. |
| Server caps | Unpaged-list caps 100/200/500 repeated 14 times in `lib/shell` and `lib/ui`. |
| Currency | The `KZT` to tenge sign rule copied 5 times. |
| Environment | Unused DEV issuer URL in `lib/config.dart`; `ZANGAR_ENV=DEV` fixed inside `Dockerfile`. |
| BFF | Client id written twice (`ControlWeb`, `ControlAccess`); unnamed timeouts and body limit in `ControlGateway`. |

## Fixed
- `lib/ui/control_palette.dart`, `lib/net/control_timeouts.dart`, `lib/net/server_caps.dart`.
- `currencySymbol` / `tengeSign` in `lib/ui/amount_format.dart`.
- Dead DEV URL removed; `ARG ZANGAR_ENV=DEV` in `Dockerfile` (same default).
- BFF: `ControlAccess.CLIENT_ID`, named timeout and body-limit constants.

## Kept and why
- `android/app/google-services.json` (lines 18, 37, 56, 75): Firebase Android client keys, public identifiers shipped in every APK.
- Secrets: the BFF reads issuer, origin, backend URL and client secret from environment variables; none are in the code.
- BFF protocol values: roles, audiences, OIDC paths, forwarded headers, path allow-list, cookie and session settings.
- `http` allowed only for `localhost`/`127.0.0.1` in `web_session.dart`.
- Permission codes are already typed constants (`lib/admin/access.dart`).
- Remaining 40 `Color(0x…)` literals: one-off reference colours local to their component (sidebar, illustrations, charts).
- Inline `t(ru, kk, en)` texts, language self-names, the product name, punctuation such as `—`, `·`, `≥`.
- UTC+5 for Almaty (`overview_stats.dart`, one place, documented); per-screen page sizes and date-picker ranges.
- Input length checks that mirror server validation (dispute decision, order note, zone and attribute sizes, promo per-user).

## Not fixed / needs owner or backend contract
- Server caps are not part of the API contract; the app would not notice a backend change. A `limit`/`truncated` field would remove the constants.
- Several money formatters (`groupAmount`, `formatTenge`, `marketing_format.tenge`, `OverviewInsights`) differ in separators; merging them changes output.
- The localization notes "latest 500" state the payment cap as text.
- `.github/workflows/control-app.yml` repeats the DEV issuer and backend URLs as fallbacks for repository variables (outside this area).

## Checks
| Check | Before | After |
|---|---|---|
| `flutter analyze --fatal-infos` | 0 issues | 0 issues |
| `flutter test` | 387 passed, 114 skipped | 387 passed, 114 skipped |
| `flutter test` with capture variables | - | 511 passed |
| Captured PNGs, byte comparison with the previous commit | 135 | 135, all identical |
| `gradle -p bff test` | 6 tests, 0 failures | 6 tests, 0 failures |
| Chrome tests `web_session_test`, `finance_test` | not run | 10 passed |
| `flutter build web --release` | not run | succeeded |

The "before" captures ran on a copy without `docs/`, so the one golden test that reads `docs/control/captures` failed there only.
Not run: Android APK build, Docker image build.
