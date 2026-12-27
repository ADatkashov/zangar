# Client — Direct Payment Mode, visual comparison (2026-12-25)

Headless captures on the reference canvas with test-server data (not DEV, not a device):

    ZANGAR_SHOTS=<dir> ZANGAR_FONTS=<flutter material_fonts> ZANGAR_DESIGN_FONTS=packages/zangar_design/fonts \
      flutter test test/direct_payment_shots_test.dart   # in apps/zangar_client

| File | Content |
|---|---|
| `ref09-before-after.jpg` | reference 09 / mock screen before / direct choose (round 2) / awaiting |
| `ref21-before-history.jpg` | reference 21 / saved cards before / payment history that replaces it in direct mode |
| `states-light-dark.jpg` | rejected, awaiting, confirmed, history, detail; dark set |

## Compare rounds (reference 09)

Round 1: the CTA fell below the first viewport because the instructions card preceded it (significant) —
fixed, the card now follows the CTA while choosing and precedes it before "I paid". The awaiting card's
button read «Обновить сессию» (significant) — fixed to «Проверить статус».
Round 2: header, service card, amount card, method list and CTA follow the reference composition.

## Kept deviations (DIRECT, ADR/contract override the picture)

| Severity | Deviation | Reason |
|---|---|---|
| significant | No Halyk, Apple Pay, saved cards, "secure payment" toggle card or «Оплатить» button | ZANGAR takes no money; methods are what the business accepts |
| significant | Two steps: choose the method, then «Я оплатил» with a confirmation dialog; status stays "awaiting" | A client claim never means paid |
| significant | Reference 21 is not reachable in direct mode: the profile row opens payment history | No saved methods, autopay or cards to manage |
| minor | Generic method glyphs instead of provider logos | No licensed marks |
| minor | «Комиссия ZANGAR 0 ₸», recipient line, direct-money and fiscal-receipt note | Contract wording |
| minor | History rows show the ISO date | Unchanged from before this work |
| minor | Service photo is a placeholder in the capture | Headless harness has no image |

States without an owner reference (awaiting, confirmed, rejected, detail, returns) use the same tokens
and cards. Not verified: emulator, physical device, iOS, live backend.
