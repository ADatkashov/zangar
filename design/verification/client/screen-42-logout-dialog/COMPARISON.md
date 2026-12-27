# Screen 42 — logout-dialog (ref `11.09.52 (12).jpeg`) — headless render
Composition matches (red icon tile, title, body, primary «Выйти», secondary «Отмена») over the profile. Deviation: body text explains that data is kept in the account (real behaviour, ADR identity) instead of the ref sentence.
Status: VISUAL_VERIFIED (headless, single documented round).

## Second-round independent audit (2026-12-22) — README #45, ref `11.09.52 (12).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), harness `P7 profile destinations`.
Round 2a discrepancies: minor — dialog corner radius 48 u vs ~30 u in the reference (fixed: 32 u); minor — buttons taller than the reference (shared `GradientPill`/`LavenderPill`, not changed here); minor — secondary label «Отменить» vs «Отмена» (global `cancel` string reused by many dialogs). Layout (red tile, title, body, primary + lavender secondary, dimmed profile behind) matches.
Kept deviations: (1) body copy states that orders, favourites and addresses stay with the account (real behaviour; the reference sentence «вернётесь на экран входа» would be inaccurate — sign-out lands on the «До новых встреч» screen, screen 43); (2) the profile behind the scrim is the real signed-in Profile tab without the reference's wallet/Plus content (see screen 28 absences); (3) scrim is a plain dim, not a blur.
Round 2b: radius now matches. Status stays VISUAL_VERIFIED (2 rounds).
