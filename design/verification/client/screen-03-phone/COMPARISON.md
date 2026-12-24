# Screen 3 — Phone sign-in (ref `11.09.51 (4).jpeg`) — headless render, 400x800 @2x
Rounds: 3 (before p0 → p1 → p3 → p4). Gem, title, subtitle, label, field, button, «или», passkey and safe-login card aligned within a few dp.
Kept deviations: language pill added (ref has none, 3 languages required); disabled Get-code until valid +7 number; 48 dp buttons (a11y); passkey/safe-login only where backend supports.
Status: VISUAL_VERIFIED (headless). Navigation: see NAVIGATION_MAP.md (pending).

## Re-check 2026-12-24
Capture: `after.png` (headless, 2026-12-24). Composition, order of blocks, field, Passkey button and safe-login card match.
Kept deviations: RU/KK/EN switcher (not in the mock, functional); «Получить код» is disabled until the number is complete (the mock shows it active with an empty field); Manrope and shared wave backdrop instead of the mock's shapes. No major findings.
