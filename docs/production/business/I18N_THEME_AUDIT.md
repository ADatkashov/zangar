# Business app: RU / KK / EN, dark theme, 320dp + 200% text audit

Scope: `apps/zangar_business`. Method: static key analysis of every dictionary
(`lib/ui/localization/*.dart`, `lib/ui/strings_biz.dart`) plus a widget sweep
(dark theme, 320x568 dp, text scale 2.0) in all three languages.

## Findings

| # | Severity | Finding | Resolution |
|---|----------|---------|------------|
| 1 | major | EN key typo: `companyStatusVerified` instead of `companyStatusActive` in `company.dart`; the company profile status chip fell back to the Russian text in English UI. | Key renamed. |
| 2 | major | `mapTitle` (tooltip of the map button on the order summary card) was not defined in any dictionary; the raw key was shown/read by screen readers. | Added RU/KK/EN to `strings_biz.dart`. |
| 3 | minor | KK `wd6` (Saturday, short) was the Russian `Сб`; Kazakh is `Сн` (consistent with `sat`, `weekdaysKk`). | Fixed. |
| 4 | info | 23 KK values equal RU (Компания, Клиент, Платформа, Телефон, фото, рейтинг, Статистика, Смета, мин, Профиль, Команда, Ср ...). Reviewed: all are accepted Kazakh usage / loanwords, no change. | none |
| 5 | info | Dark theme, 320dp, 200% text: no overflow or exception on Today, Employee, Service categories (existing test), Queue, Services, Team, Schedule, Reviews, Notifications (new test); existing tests cover the order queue, service wizard, work report, complete order. | none |

Key parity after the fix: 780 keys in each of RU, KK, EN (plus bizStrings parity).

## Not covered / limits

- Screens that need a specific backend fixture and have no harness for 320dp/200% (dispute detail, estimate edit,
  order details with photos) rely on their existing widget tests; no new defect was observed there but they were not
  re-measured in dark at 200%.
- Real-device rendering of Kazakh glyphs was not checked (only widget tests); no screenshots were captured in this task.
- Dynamic backend text (names, addresses, service titles) is shown as received and is not translated.

## Tests added

`apps/zangar_business/test/i18n_theme_audit_test.dart`: key parity across languages, every literal `s['key']` used in
`lib/` is defined, no Cyrillic in EN, regression assertions for the fixed keys, dark/320dp/200% sweep per language.
`Strings.tableKeys/tableEntries` were added as test hooks.
