# Pro app localization audit (RU / KK / EN)

Scope: `apps/zangar_pro` only. Tables live in `lib/ui/localization/*.dart` and `lib/ui/strings_design.dart`, merged by `Strings` (`lib/ui/strings.dart`).

## 1. Key parity
- Before the audit the three tables were symmetric for all pre-existing keys (no missing key, no empty value, placeholders `{n}`, `{max}`, `{total}`, `{v}`, `{date}` identical).
- New guard: `test/localization_parity_test.dart` fails on (a) any key missing in one language, (b) an empty value, (c) placeholder mismatch, (d) Cyrillic in EN, (e) a KK value identical to RU unless the key is on the reviewed allowlist (loanwords/units: Смета, Камера, Галерея, Материал, Профиль, Клиент, Рейтинг, МБ, км, мин, м, «{n} фото»), (f) a literal `s['key']` used in `lib/` that does not exist in the table.
- The key table is exposed through `Strings.table(lang)`.
- Kazakh review: all other KK values contain Kazakh-specific letters or are real Kazakh words; no Russian copies found beyond the allowlist.
- Not covered by the test: dynamic keys such as `s['pS${status}']` (the lookup falls back to RU, then to the key text).

## 2. Hardcoded user-visible strings
Searched `Text('...')`, `tooltip`, `semanticLabel`, `hintText`, `labelText`, `SnackBar`, dialogs.
- No user-visible hardcoded text found. Remaining literals are intentional: brand `ZANGAR`/`ZANGAR Pro` (proper noun), `₸` currency glyph, bullet `•`, language self-names (`Русский`/`Қазақша`/`English`, shown in their own language by design).
- `estimate_line_screen.dart` `_units` holds RU unit codes stored in the estimate payload; they are shown through `unit_*` keys.

## 3. Plurals
- One helper: `lib/ui/plural.dart` (`pluralForm`, `Strings.plural(base, n)`) looks up `<base>One|Few|Many`: RU 1/2-4/5+ (11-14 -> many, 21 -> one), KK and EN one/many (KK nouns after a numeral stay singular, so the forms are equal; KK/EN carry a `Few` key equal to `Many` for table symmetry).
- Replaced two hand-rolled implementations (`formatOrdersCount`, `_todayJobsLabel` in `profile_screen.dart`).
- Fixed defects: EN "1 photos" (`photoCountN` -> `photoCount*`), RU/KK/EN reviews unit after the number (`reviewsLower` -> `reviewsLower*`: 1 отзыв / 2 отзыва / 5 отзывов; 1 review / 2 reviews).
- Tests: `plural forms` group in the parity test.
- Labels of the form `Label: {n}` (`estItemsCount`, `secActiveCount`) are invariable and need no plural.

## 4. Number / date / currency
- Money: single formatter `ProKit.money` (groups of three with a regular space, trailing `₸`) - same output in all languages; the price field uses `groupThousands`. Consistent. Space is not non-breaking by design of the owner references (a long amount may wrap before `₸`; not changed).
- Dates: manual helpers in `strings.dart`/`schedule_format.dart` (`formatWhen`, `formatDay`, `formatDayLong`, `formatTimeRange`, `weekdayShort`, `monthLabel`, `formatWeekdayDate`) with RU/KK/EN month and weekday names, all 24-hour `HH:mm`. Time-only helpers in `dispute_list_card.dart`, `support_list_card.dart`, `job_status_banner.dart` also 24h. No `intl`/AM-PM usage.
- Remaining: Russian month genitive forms are used for «11 декабря»; KK/EN use the same name for day-month headers (KK would take a case ending in prose; kept to match the references).

## 5. Errors
- API errors are never rendered raw: `JobsApiException` is mapped to localized keys (`photoStorageOff`, `photoLimit`, `photoStageOver`, `photoUploadFailed`, `photoOffline`, `actionFailed`, `actionStale`, `saveFailed`, `loadFailedBody`, `offlineTitle`...). `pro_auth.dart` stores only `e.runtimeType` (never the message). No `$e`/`e.message` interpolation in `lib/`.
- Support thread messages (`r.message`) and estimate/line titles are user content from the server and are shown as received.

## Checks
See the commit / handoff report for the exact commands and results.
