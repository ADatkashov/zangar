# Hardcode audit: Client app (`apps/zangar_client`)

## Found
No secrets, tokens, test accounts, fake users/orders/specialists or client-side prices/commissions/discounts were found in `lib/`, `android/` or `ios/` by the searches used (literal assignments, URLs, phone/UUID shapes, money words). Findings:

| Category | Finding |
|---|---|
| Environment URL | 1: DEV issuer constant in `lib/config.dart`, used only by a test |
| City / address | 3: `BookingDraft.address` appended "Алматы" to any address (unused getter, `lib/booking/models.dart`); unused `lib/shell/shell_header.dart` showed a fixed city; default slug `almaty` repeated (`booking/http_backend.dart`, `shell/addresses_screen.dart`) |
| Time zone | 2: UTC+5 written twice (`checkout/checkout_controller.dart`, `booking/http_backend.dart`) |
| Duplicated limits / intervals | booking window of 14 days (2 places); order poll intervals 20 s and 15 s (2 and 3 places); unnamed page maximum 50 |
| Colours | `#D92D20` x15, `#F5A623` x9, `#6D28D9` x7, `#D93A3A` x6 and two repeated gradients, spread over the screens |

## Fixed
- DEV issuer moved into `test/adapters_test.dart`; production code holds no environment URL.
- Both pieces of dead code removed.
- `lib/service_area.dart`: default city, service-city offset, booking window.
- `OrdersController.defaultPollInterval`, `OrdersController.maxPageSize`, `OrderDetailController.defaultPollInterval`.
- `lib/ui/ref_colors.dart`: the shared mock-up colours and gradients. Values unchanged.

## Kept, and why
- `String.fromEnvironment` keys for issuer, environment label and service URL: already the right source, with no defaults.
- Transport timeouts (100 s, 120 s photo upload, 15 s location), debounce and animation durations: technical, local.
- Input limits mirroring the server (photos 5 and 10 MB, review photos 5, comment 300, return reason 500, search 120, card digits 4): the contract publishes none of them.
- `KZT` checks in the payment screens: protocol guard. `₸` suffix in the search price filter: the product's only currency.
- City icons by slug and address icons by title keywords: decoration with a generic fallback.
- Language names and flag colours, the `ZANGAR` brand, phone number examples in RU/KK/EN strings.
- The `city` string ("Алматы") as the label before home data arrives: matches the default city slug.
- Single-use mock-up colours and `u(...)` sizes local to one component.

## Not fixed, needs an owner or backend decision
- One default city, not the profile city, feeds `HttpBackend.listServices()` (also used to enrich the booking list with master and price). Changing it changes behaviour.
- The checkout clock assumes UTC+5 even when the slots answer states another offset; a second time zone needs the offset in the contract.
- Strings that name Almaty (home services text, marketing quiet hours) need wording decisions once a second city opens.
- Near-duplicate tones remain different on purpose (no visual change): `#D92D20` / `#D93A3A` / `#E5202E`, stars `#F5A623` / `#F5A524` (`account/reviews_screen.dart`).
- `zangar_design` has no exported danger or star token and repeats `#D92D20` in `checkout/fields.dart`.
- `android/app/build.gradle.kts` signs release builds with the debug key; production signing is owner-gated.

## Checks
| Check | Before | After |
|---|---|---|
| `flutter analyze --fatal-infos` | clean | clean |
| `flutter test` | 446 passed, 28 skipped | 446 passed, 28 skipped |
| `test/design_shots_test.dart` captures | 46 PNG | 46 PNG, byte-identical |

The captures were compared after the constants and colour commits; the later change touches no widget.
