# Screen 2 - Welcome onboarding: reference vs implementation

Reference: `design/home-services/client/WhatsApp Image 2026-12-12 at 11.09.51 (3).jpeg` (800x1600 = 400x800 dp @2x). Capture: `test/design_shots_test.dart` (`P2 welcome`), headless, 400x800 dp @2x. Image `25-reference-before-after.png` = reference | before | after. Not a device capture.

Reference inventory: lavender wash with soft blobs; compact RU language pill top-right (globe, RU, chevron, soft shadow); gem + black ZANGAR wordmark at the top; two-line bold headline "Все услуги для вашего дома"; two-line grey subtitle with a deliberate break; illustration (house with warm windows, five floating rounded tiles: wrench-screwdriver and drill in violet, roller / AC / faucet in lavender); pager dots (first lit); full-width violet gradient "Продолжить"; lavender "Войти в аккаунт"; "Нет аккаунта? Зарегистрироваться" (violet link).

## Before -> deltas found
| Item | Before | Severity |
|---|---|---|
| Header block | gem/wordmark/headline 100-120 px too low (centred column), pill 85 px tall | major |
| Subtitle | wrapped at a different place, wider than the reference | minor |
| Illustration | house fills the canvas, tiles overlap roof; tiles small and pale | major |
| Buttons / margins | 24 dp side margin, 54 dp tall; register text too large | minor |
| Wordmark colour | brand navy instead of near-black | minor |

## Rounds
- R1: top-anchored layout, pill overlay, margins 16, buttons 48, register 14sp, tiles 52, wordmark ink. Found headline 25 px low, house/tiles collision.
- R2: gem/headline offsets, illustration canvas 340x220 with reference tile positions. Found house too high so tiles hit the chimney.
- R3: house lowered/enlarged in the canvas (304x172), lavender tile fill. Final `25-after.png`: gem 127-265 (ref 130-275), wordmark 300-355 (ref 298-350), headline 410-525 (ref 410-525), subtitle 567/608 (ref 565/617), dots y 1170 (ref 1172), primary centre 1272 (ref 1273), secondary 1384 (ref 1385).

## Kept deviations
| Item | Reason |
|---|---|
| Button height 48 dp vs ~41 dp in the reference | accessibility minimum touch target; verified by test |
| Pill tap target 48 dp (visual pill 34 dp as in the reference) | accessibility |
| House is drawn vector shapes, flatter than the painterly reference; tile glyphs are closest Material icons (reference has AC unit, drill, faucet artwork) | no bundled artwork asset; recorded in BLOCKERS as optional asset need |
| Register line ~5 dp higher than the reference | bottom-anchored layout with safe area |
| Wash blobs slightly stronger than the reference | shared `ZangarWaves.light` used by other screens; not changed here |
| Slides 2-3 keep icon medallions | the reference shows one slide only; copy is real product copy |

Behaviour (unchanged): shown once per install, language chip cycles RU/KK/EN, Continue pages then finishes, "Войти" and "Зарегистрироваться" go to phone sign-in (account is created by OTP server-side), guest entry stays available after sign-in screen back/close. No backend.
