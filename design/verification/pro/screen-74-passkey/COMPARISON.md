# Screen 74 - Passkey management
Round 1 audit (capture pro74). The app explains Passkey is offered by ZANGAR Identity at sign-in and the app keeps no key registry; the reference lists keys with Добавить Passkey. GAP major: no key list/add (Identity owns it; no API). Honest explanatory card instead of fake controls. Status stays AUDITED.

## Round 2 (fidelity pass, headless 512x768 light; dark/320 checked via shell + layout tests)
Round 2. Before/after: compare-round2-*.png. Reference 74 is the green band variant with the hint line Вход без пароля — быстро и безопасно: fixed (new passkeySubtitle string RU/KK/EN, band + rounded sheet). Remaining GAP by API: key list, Активно/Основной badges and Добавить Passkey need a passkey registry the SDK does not expose; honest hero + how-it-works card kept.

## Final pass 2026-12-24: visual comparison NOT PASSED
`compare-final.png` (reference | app, headless capture). Fixed: hero title 'Passkey'; how-it-works is the tinted shield note of the reference. Remaining: key list, 'Активно/Основной' badges and 'Добавить Passkey' (no passkey registry API).

## 2026-12-26: passkey registry available (`compare-passkey-2026-12-26.png`, reference | app)
Identity now lists, adds and removes passkeys, so the screen follows the reference: state hero with «Активно» (only when a key exists), «Мои ключи доступа» cards, «Добавить Passkey» card, «Как это работает?». Capture uses fixture keys (names/dates only). Kept deviations: «Основной» and «Этот телефон» are absent (a passkey has no such data); the row chevron is a remove button (no key detail screen); every key has the phone glyph (the device kind is unknown). Not verified on a physical device.
