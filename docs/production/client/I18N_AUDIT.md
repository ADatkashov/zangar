# Client RU/KK/EN localization audit

Scope: `apps/zangar_client` (client app). Guard test: `apps/zangar_client/test/i18n_completeness_test.dart`.

## What the test enforces
Covers all 12 translation tables (`lib/ui/strings.dart` read from source because its table is private; the 11 `strings_*.dart` tables imported and cross-checked against the parser).
- every key exists in ru, kk and en; no empty value;
- placeholders (`{n}`, `%s`, `$x`) match across languages;
- ru != en and kk != en for values with words (allow-list: brand `Passkey`, `env`, `langName`);
- kk != ru, except an explicit loanword allow-list (Фото, Смета, Профиль, Позиция, Аккаунт, Алматы, Passkey (биометрия), Телефон (SMS-код)); kk values with 4+ words may not be mostly Russian words;
- no Cyrillic in English values;
- a key is defined in only one table (the lookup order in `Strings.operator []` silently lets the first table win).

## Defects found and fixed
| # | Defect | Fix |
|---|--------|-----|
| 1 | `loggedOutTitle/Body/Button` duplicated (identical) in `strings_shell.dart` and `strings.dart`; the shell copy was dead | removed the dead copy from `strings_shell.dart` |
| 2 | Search results header «Найдено N услуг» hardcoded in Russian in `search_screen.dart`; kk/en fell back to a generic label | plural forms moved to `srFoundSvcOne/Few/Many` in `strings_search.dart` (ru 3 forms, kk 1 form, en one/other) |
| 3 | Search card rating and Favorites card rating always used a decimal comma, also in English | both use `ratingLabel(lang, …)` (comma ru/kk, point en) like the rest of the app |
| 4 | Notification quiet-hours time picker followed the platform: English locale showed 12h AM/PM | picker forced to 24h (`alwaysUse24HourFormat`) |

## Verified, no change needed
- No hardcoded user-visible Cyrillic/Latin literal in widgets remains apart from the brand `ZANGAR`, the language picker's native names (`Қазақша`, `Русский`, `English` and their native subtitles, intentional) and technical glyphs (`•••• 1234`, `№`, `₸`, `—`).
- Dates: `formatDay`/`formatDayShort`/`weekdayShort` use per-language month/weekday tables (kk month names are Kazakh).
- Time: `formatTime` is always `HH:mm` (24h).
- Money: `formatPrice` is `1 234 ₸` (space-grouped, `₸` suffix) in every language; filter fields use the `₸` suffix.
- Plurals: ru review/experience/service counts have 1/few/many forms; kk has no grammatical plural after numerals; en has one/other.

## Open observations (not changed)
- `BookingDraft.address` in `lib/booking/models.dart` hardcodes `кв.` and `Алматы`; the getter has no UI caller today, but it must be localized or removed before use.
- The KK copy is team-written and not yet reviewed by a native speaker (see header comments in the strings files). The test checks structure, not linguistic quality.
- `addresses_screen.dart` guesses an icon from address labels via ru/kk/en substrings (data heuristic, not UI copy).
