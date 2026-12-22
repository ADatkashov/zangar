# Pro screen 1 - Splash

Reference: `design/home-services/pro/WhatsApp Image 2026-12-12 at 22.22.27 (3).jpeg` (900x1600, only variant).
Capture: headless Flutter test render (`test/support/shell_captures.dart`, `pro01`, `pro01-dark`) at 450x800 dp (reference aspect 9:16), exported 1024 px wide. Not a device capture.

Files: `00-reference.png`, `01-before-ref01-splash.jpg` (previous state, from main; reference | capture | overlay), `02-after-light.png`, `03-after-dark.png`, `04-reference-after-overlay.png` (reference | after | 50 % overlay).

## Reference inventory
Cream ground #FBF6F0; ribbon-hexagon mark (two light ribbons, two darker fold pieces, house-shaped opening, chimney, four-pane window) 40 % of the width, top at 33 % of the height; heavy wide "ZANGAR" in near-black green; letter-spaced "PRO" in emerald below; no button, no progress indicator, no tab bar.

## Before (main)
Solid filled hexagon mark with a diamond cut-out (different logo), group sitting too high (top ~21 %), narrower wordmark, spinner.

## Compare rounds
| Round | Finding | Severity | Action |
|---|---|---|---|
| 0 | Mark is a different logo (solid hexagon vs ribbons) | blocker | Redrawn as four ribbon pieces + chimney + window from measured reference coordinates |
| 0 | Group too high; mark too small | major | Mark 40.5 % of width, top at 33 % of height |
| 1 | Compare canvas 512x768 distorted the aspect (reference is 9:16) | harness | Capture at 450x800 |
| 1 | Light-ribbon tail sticking out of the lower-right fold; wordmark ~17 px low; PRO line too loose; bottom ribbon brighter than reference | major/minor | Tail removed, gap and line height tightened, gradient toned down |
| 2 | Ground #FDF5F2 (app) vs #FBF6F0 (reference) | minor | Splash light ground set to the reference value |
| 3 | Dark theme: wordmark dark green on near-black (unreadable, pre-existing) | major | Light ink in dark theme |

## Kept deviations
- Wordmark uses Manrope 900 (bundled font); the reference uses a wider geometric sans. Letters are slightly narrower and PRO letter-spacing ~10 % tighter. No licensed font for the reference face is in the repo.
- A small, quiet progress ring stays 7 % above the bottom: the reference has none, but the splash is the real "restoring session" state and a frozen-looking screen on a slow network is worse. Not a dead control.
- Dark theme has no reference; same layout with light ink.

## Data / backend
None. No API, migration or contract change.
