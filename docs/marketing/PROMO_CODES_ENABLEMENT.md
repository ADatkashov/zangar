# Promo codes: state with the flags off, and what switching them on changes

Agent: ZANGAR-GROWTH. Checked 2027-01-01. Switching either flag is an owner decision.

Update 2027-01-01: the owner approved switching `marketing.promo_codes` on in DEV and leaving it on. It is switched with
`Home Services DEV Demo`, mode `promo_on` (`promo_off` reverses it). The DEV state below is from before that.

## DEV state

Read-only queries on the DEV databases, 2027-01-01.

| | `marketing.promo_codes` (Home Services, own table `mkt_feature_flag`) | `beauty.promo_codes` (platform Feature Flags) |
|---|---|---|
| Flag | off | no row, so off |
| Codes | 16 synthetic smoke codes, none usable | none |
| Redemptions | 15, all released | none |
| Behaviour with the flag off | smoke run 53030689663: client quote answers 404 `feature_disabled` | `Beauty DEV Demo` step `DEMO_PROMO` |

The Home Services DEV smoke (`services/home-services/ops/dev_marketing.py`) switches `marketing.promo_codes` on for its
own promo check and puts the previous value back. Every smoke run therefore enables it for a short time.

## Tests

- Backend, run locally on 2027-01-01 with PostgreSQL 17 containers, 36 tests, no failures or skips:
  `PromoApiTest` 9, `PromoCalculatorTest` 2, `MarketingApiTest` 14, `PromoPaymentTest` 4, `MarketingPaymentHookTest` 3,
  `PromoEligibilityTest` 2, `MarketingBudgetTest` 1, `ControlPromoBannerEditTest` 1.
- Apps: not run locally (no Flutter SDK in the session). Latest `main` runs of the Client, Business, Control and Pro
  workflows succeeded (53132757140, 53155503923, 53135275654, 53155508526). They include `promo_code_test.dart` and
  `beauty_test.dart` (Client, no code field when codes are off), `v31_marketing_shell_test.dart` and
  `promo_screens_test.dart` (Control), `marketing_test.dart` and `beauty_v2_test.dart` (Business).

## Switching `marketing.promo_codes` on (Home Services)

Who: Control, `PUT /api/v1/control/marketing/flags/marketing.promo_codes`.

- Business app: the partner can create, list and deactivate its codes.
- Control: list, create, edit, activate and deactivate codes (404 while off).
- Client app: the promo card appears on unpaid orders with an amount; quote and apply start working.
- A confirmed discount lowers what the client pays (direct payment and online), and the code's budget and limits move.
- Codes created earlier and still within their dates become usable at once. On DEV there are none.
- ZANGAR or shared funding stays refused: it needs `marketing.platform_funding`, which is off.

Switching it off again: no new codes or applications. Discounts already reserved are still charged, redeemed, reversed
and released. While it is off nobody can list or deactivate codes (partner and Control answer 404), and the Client app
hides "remove" on a discount already applied.

## Switching `beauty.promo_codes` on (Beauty)

Who: a Control flag writer, `PUT /api/v1/control/feature-flags/beauty.promo_codes`. The DEV Control test account is not one.

- Business app: the salon can create codes (today it only lists them).
- Client app: a code field appears on confirmation and on the appointment; quote and apply start working.
- Fixed-price services only; the salon funds the discount; ZANGAR and shared funding are refused.
- Control has no Beauty promo screen or API: codes are visible to the salon only.

Switching it off again: no new codes or applications. Reservations are still honoured, and the client can still remove
its own code.

## Not verified

- The full Beauty code lifecycle on DEV (needs the flag on).
- App screens against DEV with either flag.
- Nothing in PROD. Enabling there is a separate owner decision.
