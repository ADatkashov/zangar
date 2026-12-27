> Superseded 2026-12-24: the owner replaced this reference. Current evidence: `../profile-settings-2026-12-24/`.

# Screen 32 — settings-hub (ref `11.09.52 (1).jpeg`) — headless render
Single round; composition matches (profile card, grouped menu, support/about card, logout). Honest deviations: «Удалить аккаунт» row omitted (screen 44 is BLOCKED — no account-deletion contract); photo is an initial avatar (no upload contract); extra real row «Рассылки и акции» (consent screen); «О приложении» shows no version value; bottom nav not shown (pushed screen, Back returns to Profile).
Status: VISUAL_VERIFIED (headless).

## Second-round independent audit (2026-12-22) — README #34, ref `11.09.52 (1).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), harness `P7 profile destinations`.
Round 2a discrepancies: minor — profile header card 32 u radius / 28 u padding with a heavy border vs the lighter ~24 u card of the reference; row rhythm (51 px pitch vs 50 px), grouping (7 + 2 + logout), icon set and destructive colours already match. The shared `RefGroup`/`RefRow` rows (also used by the Profile tab, screen 28) were deliberately left untouched.
Fix: header card radius 24 u, 55 % alpha border, 22 u padding.
Round 2b: header card proportions now match.
Kept deviations: (1) «Удалить аккаунт» row absent — screen 44 is BLOCKED (no account-deletion contract, legal/retention), a row would be a dead control; (2) the header shows the initial avatar and the saved name only — no photo upload and the client holds no phone value; (3) extra real row «Рассылки и акции» (consent) the reference does not have; (4) «О приложении» shows the environment label, not the mock «v1.0.0»; (5) bottom navigation is not drawn — pushed screen, Back returns to Profile; (6) the theme row shows the real stored mode («Системная» by default) instead of «Светлая».
Status stays VISUAL_VERIFIED (2 rounds).
