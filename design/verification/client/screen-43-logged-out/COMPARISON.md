# Screen 43 — Logged-out screen (ref `11.09.52 (13).jpeg`) — headless render
Correction: an earlier note said this screen was missing. `LoggedOutScreen` already exists and `lib/app.dart` shows it after an explicit logout (`_showLoggedOut`), with «Войти в аккаунт», «Зарегистрироваться» and «Вернуться на главную» (guest Home). Single compare round: composition, hierarchy and CTA order match.
Deviations: block sits lower than the ref; the Almaty skyline photo-art is replaced by a flat token-colour illustration and the logo is the design-system mark (no copied artwork); a cold launch while signed out still lands on Home (guest mode).
Status: VISUAL_VERIFIED (headless).

## Second-round independent audit (2026-12-22) — README #46, ref `11.09.52 (13).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), harness `P2 logged out`.
Round 2a (before) discrepancies: major — the content block sat ~60 px (per 1000) lower than the reference (flex 3:4 spacers; logo top at 21 % vs 16.5 %, primary CTA at 53 % vs 47 %); minor — brand mark slightly larger than the reference (92 vs ~84 dp), skyline band 190 dp vs ~240 dp tall.
Fix: spacer ratio 3:7 (block top / CTA now within ~1-2 % of the reference), mark 84 dp, illustration band 240 dp. Behaviour, keys and strings unchanged.
Round 2b (after): vertical rhythm of logo, title, subtitle, CTA, secondary CTA and «Вернуться на главную» matches the reference.
Kept deviations: (1) the reference city photo-art (Almaty skyline with mist) is a raster illustration we do not have rights/assets for — the flat drawn skyline in token lavenders stays (asset absence, owner-supplied art would replace `_SkylinePainter`); (2) the reference logo has rounded teardrop petals and a pearl gradient, here the design-system four-circle mark; (3) primary CTA is the existing purple→indigo gradient, the reference is a flatter saturated violet; (4) status bar/home indicator are not part of the headless canvas; (5) a cold launch while signed out still lands on Home (guest mode), as recorded in round 1.
Status stays VISUAL_VERIFIED (2 rounds).
