# Screen 1 - Splash: reference vs implementation

Reference: `design/home-services/client/WhatsApp Image 2026-12-12 at 11.09.51 (2).jpeg` (800x1600 = 400x800 dp @2x). Captures: `test/design_shots_test.dart` (`P2 auth screens`) with real Manrope/Inter, 400x800 dp @2x, headless (not a device). Three-way image: `24-reference-before-after.png` (reference | before | after). Before = `24-before.png`, after = `24-after.png`.

Reference inventory: near-black indigo field (#220263 top, #1F036A centre, #2B067A lower) with violet blooms right and lower-left; four glowing ribbon rims (top-left sweep, right swell, lower-left arc, bottom-right swell); glassy gem mark 224 px wide centred at y=630; "ZANGAR" heavy white wordmark 432 px wide, cap 68 px, y 787-855; two-line lavender tagline y 915-990 (width 434 px); three pager dots y=1243, middle lit; status bar and home indicator (device chrome).

## Before (discrepancies)
| # | Item | Before | Severity |
|---|---|---|---|
| 1 | Background | flat saturated blue, hairline arcs, no glow | major |
| 2 | Gem | 182 px wide, centre y 580 | minor |
| 3 | Wordmark | 370 px wide, y 745-808 (too high, too narrow) | major |
| 4 | Tagline | 14 dp, y 870-935, width 388 px | minor |
| 5 | Loading / dots | single spinner at y 1040, no dots | major |

## Round 1 -> 3
- R1: new backdrop (4 ribbons, blooms), gem 148, wordmark tracking, tagline 16, dots. Found: block 40 px too low, wordmark thin/tracked too wide, ribbons hairline-sharp, bottom-centre and bottom-right too bright, left bloom too dim. Sampled 16 pixels against the reference to tune base colours.
- R2: side-by-side again: gem-to-wordmark gap 25 px too large, ribbons still read as thin lines, wordmark cap height 63 vs 68. Gem box trimmed, wordmark 48 w800 / tracking 3.2, wider soft glow strokes.
- R3 (final `24-after.png`): gem 525-738 (ref 520-745), wordmark x 192-617 / y 787-860 (ref 184-616 / 787-855), tagline y 935/975 (ref 930/970), dots y 1243 (ref 1243).

## After (remaining deltas)
| Item | Delta | Severity | Decision |
|---|---|---|---|
| Ribbons | drawn glow paths, less volumetric than the reference's 3D light; lower-left rim less hot | minor | kept: no bundled artwork asset; drawn paths scale to any screen |
| Gem | existing vector mark, flatter glass than the reference render | minor | kept: shared brand asset, not changed in this screen |
| Wordmark | Manrope w800 + tracking vs the reference's wider geometric face | minor | kept: not in the design system |
| Dots | animated loading dots (lit dot travels); the reference shows static pager dots | accepted | honest loading state, not carousel decoration; static capture shows the first dot lit |
| Status bar / home indicator | absent in the capture | n/a | device chrome |

Statement of scope: this is a headless render comparison. A device/emulator capture of the splash on the DEV APK has not been done (the splash is visible only during session restore) and is not claimed.
