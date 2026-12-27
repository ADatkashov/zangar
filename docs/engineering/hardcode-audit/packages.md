# Hardcode audit: shared Flutter packages (`packages/**`)

Scope: `zangar_design`, `zangar_identity`, `zangar_maps_launcher`, `zangar_phone_signin`, `zangar_push`. Public APIs are unchanged.

## Found

| Category | Finding | Where (`packages/`) |
| --- | --- | --- |
| Secrets, keys, passwords | 0 real. One throwaway secret-shaped test input. | `zangar_design/test/clipboard_test.dart:44` |
| Environment URLs, IPs, ports | 0. The issuer and API base URL are passed in by the apps. | |
| Fake data, prices, cities, business limits | 0. Prices reach components already formatted; OTP length and limits come from the server. | |
| Unnamed timeout | 1 | `zangar_identity/lib/src/session.dart` (native sign-in step, 25 s) |
| Repeated colour outside tokens | 1 (4 copies) | `zangar_design/lib/src/checkout/fields.dart` (`0xFFD92D20`) |
| Repeated magic value | 1 (3 copies) | `zangar_maps_launcher/lib/src/nav_app.dart` (map zoom 16) |
| UI text without KK/EN | 3 Android notification channel names (RU/EN only) | `zangar_push/lib/src/firebase_transport.dart:65-67` |
| Broken test (found by the baseline) | 1 | `zangar_push/test/settings_screen_test.dart` |

## Fixed

- The 25 s timeout, the checkout error red and the map zoom are named constants with the same values.
- The push settings test fixture was inferred as `Map<String, bool>`, so its mock server threw while merging a save. The fixture is now
  `Map<String, dynamic>`; assertions are unchanged.

## Kept, and why

- Design tokens (`tokens.dart`, `theme.dart`, `home/home_tokens.dart`) are the source of colours, spacing and motion.
- Component-local reference colours, sizes and durations (home art and painters, checkout, service screens, sign-in view): design-reference
  values local to one component.
- `0xFFFFB400` in `service/details.dart` (rating star) and `checkout/success_badge.dart` (confetti): same value, unrelated meanings.
- `ColdStartPolicy`, `OtpSendGuard`, push revoke timeout, token expiry skew: already named, injectable defaults.
- OIDC client ids and redirect schemes (`IdentityApp`), Keycloak endpoint paths, push API paths, push channel ids: protocol contract.
- `localhost` / `127.0.0.1` in `identity/lib/src/config.dart`: the only hosts allowed without https.
- Phone countries, grouping and sample hints (`phone_number.dart`, `phone.dart`): input formatting; the server validates.
- Navigator URL schemes, web hosts and brand names and brand colours (`zangar_maps_launcher`): public provider contracts.
- RU/KK/EN maps inside packages (`strings.dart`, push settings, cold start): these are the packages' localization.
- Test fixtures and Keycloak integration tests.

## Not fixed, needs a decision or a change outside `packages/`

- Notification channel names are bilingual "RU / EN" with no Kazakh. Localizing them changes visible Russian text and needs the app
  locale in the transport; owner decision.
- No workflow runs the package tests (only the apps'), which is how the broken push test went unnoticed. CI should run
  `flutter analyze --fatal-infos` and `flutter test` in each `packages/*`. `zangar_push` currently has 2 pre-existing infos
  (deprecated `material.dart` import) that `--fatal-infos` would reject.

## Checks

| Check | Before | After |
| --- | --- | --- |
| `zangar_design` tests | 66 passed | 66 passed (includes gallery goldens) |
| `zangar_identity` tests | 38 passed, 9 skipped | 38 passed, 9 skipped |
| `zangar_maps_launcher` tests | 11 passed | 11 passed |
| `zangar_phone_signin` tests | 24 passed | 24 passed |
| `zangar_push` tests | 26 passed, 1 failed | 27 passed |
| `flutter analyze --fatal-infos`, packages | clean except `zangar_push` (2 infos) | same |
| `flutter analyze`, four apps | no issues | no issues |

The skipped identity tests need a running Keycloak and were not run. App tests and builds were not run for this area.
