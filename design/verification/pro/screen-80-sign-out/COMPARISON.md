# Screen 80 - Sign-out confirmation
Round 1 audit (capture pro80). Reference is a bottom sheet (handle, close, rose icon tile, title, copy, red Выйти, grey Отменить) and so is the app (ref 80 rule documented in confirmProfileSignOut). Differences are only the screen behind it (the reference shows a settings screen, the app the profile) and slightly larger render scale. Status stays AUDITED pending a second round.

## Round 3 (evidence compare-round3.png)
Delta fixed: "Отмена" was a beige filled button; now a card-coloured button with a hairline outline like the mock's pale outlined cancel. Remaining: the screen behind the sheet (mock shows Settings, the app opens the sheet from Profile/Settings) and the larger render scale.

## Final pass 2026-12-24: visual comparison PASSED
`compare-final.png` (reference | app, headless capture). Fixed: rounded-square logout tile, smaller sheet title. Remaining: the page behind the sheet is Profile, the reference shows Settings.
