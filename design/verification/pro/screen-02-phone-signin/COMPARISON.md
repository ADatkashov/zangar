# Pro screen 2 - Phone sign-in

Reference: `design/home-services/pro/WhatsApp Image 2026-12-12 at 22.22.27 (1).jpeg` (only variant). Headless render at 450x800 dp (reference aspect 9:16), not a device capture. Files: `00-reference`, `01-before` (reference | main | overlay), `02-after-light`, `03-after-dark`, `04-reference-after-overlay`.

## Reference inventory
Orange roof chevron over green Z (mark 75 dp wide, top at ~84 dp), "ZANGAR Pro" 200 dp wide, spaced "HOME SERVICES"; left-aligned bold title and two-line hint; phone box (flag, +7, chevron, divider, 700 123 45 67) 62 dp high; deep-green full-width button; RU / KK / EN row with a mint pill on the chosen one near the bottom.

## Rounds
| Round | Finding | Severity | Action |
|---|---|---|---|
| 0 (main) | Everything ~20 dp too high; wordmark 41 % vs 50 % of the width; title/hint ~20 % smaller; field-to-button gap 16 vs 34 dp; language row too low | major | sizes and spacing re-measured |
| 1 | Sizes now match, but all below the mark ~30 dp too low | major | tightened gaps |
| 2 | Title block ~8 px high, field 5 px low | minor | 6 dp mark gap, 24 dp field gap |
| 3 | Dark theme: green Z unreadable on near-black | major | emeraldBright Z in dark |

## Kept deviations
- Button is pale (disabled) until a complete number is entered; the reference draws an enabled button over an empty field (mock). Business rule: continue only for a valid number.
- Placeholder digits 701... vs 700... and the flag artwork come from the shared phone field.
- Field fill is white card colour; the reference field is a slightly translucent cream. Title is Manrope, the reference face is a Google-Sans-like sans (not in repo).
- OTP is 6 digits (server challenge), see screen 3. Security flow untouched.

## Backend
None. Shared package `zangar_phone_signin`: additive `submitGap` (default unchanged); package analyze and tests pass.
