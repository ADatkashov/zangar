# Hardcode audit: ZANGAR Pro (`apps/zangar_pro`)

Scope: `apps/zangar_pro/lib`. Searched for URLs/IPs, secrets, fake data, money and limits, addresses and
coordinates, texts outside RU/KK/EN, colours, statuses, time and pagination constants. Pattern search plus
review of the hits, not a line-by-line read.

## Found
- Secrets, tokens, passwords, test accounts, phone numbers, e-mails, IPs, coordinates, fake people or orders: 0.
- URL: 1, `lib/config.dart:13` `devIssuer`, a DEV realm URL with no reference in the Pro app or its tests.
- Colours: 239 `Color(0x...)` literals outside `ui/pro_palette.dart`, many the same value repeated across screens.
- Repeated constants: estimate bounds (`ui/estimate_line_screen.dart`, `ui/estimate_editor_screen.dart`),
  unit values (`ui/estimate_line_screen.dart`, `jobs/jobs_api.dart`), UTC+5 offset
  (`ui/job_payment_card.dart`), support/dispute status strings (`ui/support_*.dart`,
  `ui/dispute_details_screen.dart`), app version default (`shell/profile_screen.dart`, `shell/profile_sheets.dart`).

## Fixed
- Repeated colours come from `ProPalette` (same values); 141 literals remain.
- `maxEstimateQty`, `maxUnitPriceTenge`, `maxEstimateTotalTenge`, unit constants and `jobUtcOffset` in
  `jobs/models.dart`; `isOpen`/`isAnswered` on the models; one `profileAppVersion`.
- `AppConfig.devIssuer` removed. Builds still receive the issuer through `--dart-define=ZANGAR_ISSUER`.

## Kept, with reason
- Remaining colours: one-screen values from the owner references, mostly inside code-drawn illustrations,
  gradients and light/dark pairs local to one component. The Material scheme in `app.dart` is the theme definition.
- Request timeouts (`JobsApi` 100 s, photo upload 120 s), 45 s refresh in `app.dart`, 60-day reschedule picker,
  picker image size/quality, layout breakpoints and sizes: single use, obvious meaning.
- `maxPhotoBytes`, `maxPhotosPerJob`: already typed constants that mirror the server.
- Text field `maxLength` and 5-character minimums: one use each, local to the form.
- Weekday and month names (`ui/schedule_format.dart`, `ui/strings.dart`): RU/KK/EN localization tables.
  Language self-names, `ZANGAR`, `Passkey`, `№`, `₸`: not translatable.

## Not fixed, needs owner or backend contract
- The app shows version `1.1.0` (`APP_VERSION` default) while `pubspec.yaml` says `1.0.0+1` and no workflow
  passes `APP_VERSION`. The default is unchanged; deciding the real version source is a release decision.
- Estimate bounds, unit list and photo limits are copies of server rules; the API does not publish them.
- `ui/dispute_details_screen.dart:50` shows the booked slot in the phone's time zone (`toLocal()`), while job
  screens show Almaty wall clock. Changing it is a behaviour change.
- The estimate line title field sets no `maxLength`; the server rejects titles over 120 characters.

## Checks (before -> after)
- `flutter analyze --fatal-infos`: no issues -> no issues.
- `flutter test`: 358 passed, 33 skipped -> 358 passed, 33 skipped.
- `test/design_shots_test.dart` captures: 204 images; 202 byte-identical, `pro33` and `pro33_dark` differ only
  in the printed wall-clock time.
- `scripts/layering_quality.py`: 0 findings (after).
