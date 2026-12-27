# Hardcode audit: Business app (`apps/zangar_business`)

Paths below are relative to `apps/zangar_business/`.

## Found
| Category | Finding |
| --- | --- |
| Colours | 588 repeated `Color(0x…)` literals in 87 files, 39 values (most: `0xFF7025EF` ~190, `0xFF2E2350` ~90, `0xFFF1EBFF` ~70). |
| City | `lib/services/services_api.dart`: every new service was sent with `city: almaty`, whatever the company's city. |
| Environment | `lib/config.dart`: unused DEV issuer URL compiled into the app. |
| Duplicated constants and logic | 100 s request timeout (6 places), initials (6), rating format (8), order-count word (3), month names (`lib/onboarding/onboarding_status.dart` copied `strings.dart`), service duration choices (2). |
| Texts outside localization | `lib/ui/finance.dart`: 18 RU/KK/EN triples written inline. |
| Secrets, test accounts, fake data | None found in `lib/`. `android/app/google-services.json:18,37`: Firebase client API key (see Kept). |

## Fixed
- `lib/ui/biz_colors.dart` names the repeated colours; ARGB values unchanged.
- A new service takes the company profile's city; `almaty` remains only when the profile has none or cannot be read.
- `AppConfig.requestTimeout`; unused `devIssuer` removed.
- `specialistInitials`, `ratingText`, `activityOrdersWord` in `lib/ui/specialist_presentation.dart`; one month table; one duration list.
- Settlement report texts moved to `lib/ui/localization/finance.dart`.

## Kept and why
- 95 `Color(0x…)` literals with one or two uses (illustrations, painters, the theme's one-off shades): local to their component.
- Field `maxLength` values: mirror the backend `@Size` limits.
- Timeouts of 15 s (access check) and 120 s (photo upload), 45 s polling, 1 s resend clock: single-purpose, local.
- Duration choices 15..180 min, the 366-day report range: UI choices within server validation.
- `₸`, `KZT` fallback, `+05:00`/Almaty wording: single-market product and wire contract.
- `orderCountText`, month and weekday tables, the `English` language name, the `ZANGAR Business` brand: localized or endonym/brand.
- `google-services.json`: Firebase client identifiers ship in every APK by design; restrict the key by package and signature in Google Cloud.
- Test fixtures, phone numbers and URLs under `test/`.

## Not fixed: needs an owner or another area
- `android/app/build.gradle.kts:38`: the release build is signed with the debug key; a release keystore is an owner-held secret.
- The palette belongs in `packages/zangar_design` if other apps share it (packages are outside this area).
- `lib/ui/team_specialist_card.dart:115` shows the rating with a dot in RU/KK, unlike every other screen. Visible change, left as is.
- Services already created for non-Almaty companies keep `city = almaty` in the database; check DEV data.
- Spacing, radii and font sizes written as numbers next to their widget were not converted.

## Checks (Flutter 3.50.1)
| Check | Before | After |
| --- | --- | --- |
| `flutter analyze --fatal-infos` | no issues | no issues |
| `flutter test` | 278 passed, 116 skipped | 279 passed, 116 skipped (+1 city test) |
| `test/*capture_test.dart`, `test/design_capture_orders_test.dart` | 100 passed | 100 passed |
| 116 captured PNGs, byte comparison | baseline | 115 identical; `execution.png` differs only in the wall-clock time it prints |

No capture covers the settlement report; its texts are unchanged.
