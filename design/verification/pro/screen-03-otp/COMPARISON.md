# Pro screen 3 - SMS code (OTP)

Reference: `design/home-services/pro/WhatsApp Image 2026-12-12 at 22.22.27 (2).jpeg`. Headless render at 450x800 dp, not a device capture. Files: `00-reference`, `01-before-main` (main before this work), `02-after-light`, `03-after-dark`, `04-reference-after-overlay` (reference | capture | 50 % overlay).

## Reference inventory
Back circle button top-left; brand lockup (house+wrench icon, "ZANGAR" with green "Pro" pill, "Home Services"); title "Подтверждение"; body with the code length; phone pill with masked number (tap = change number); code cells; full-width green "Подтвердить"; "Не получили код?" + resend link.

## Rounds
| Round | Finding | Severity | Action |
|---|---|---|---|
| before (main) | OTP was a small block under the phone form: no own page, no lockup, no back button, cells 52 dp | blocker | own OTP page |
| 1 | Page layout, lockup and title in place; cell size/radius too small | major | cells 72 dp / r16, button 64 dp / r16 |
| 2 | Phone pill and resend block spacing; gap before button | minor | pill 28x18 padding, `submitGap` 36 |
| 3 | Lockup/pill overflow at 200 % text and 320 dp | major | FittedBox lockup, ellipsis pill; test added |

## Kept deviations
- **6 cells, not 4**: the reference is a mock; OTP length is the Keycloak challenge length (6 on DEV), AGENTS.md rule. Body text shows the real length.
- Lockup icon is a drawn house+wrench glyph, not the artwork of the mock; font is Manrope.
- Resend shows the countdown (disabled) until the timer ends, then the link; the reference shows only the link.
- Masked phone `+7 ••• ••• •• 03` follows the shared masking.

## Navigation (mandatory criterion)
The OTP page is a state of the sign-in screen; system Back and the arrow return to the phone form (never close the app) - `test/otp_page_test.dart`.

## Backend
None. Shared package `zangar_phone_signin`: additive `PhoneCodeStyle` and `submitGap`; default look of other apps unchanged (package tests 23 passed).
