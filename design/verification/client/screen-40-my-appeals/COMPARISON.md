# Screen 40 — my-appeals (ref `11.09.52 (10).jpeg`) — headless render
Composition matches (filter chips with counts, appeal cards with status chips, create button). Deviations: real status set (Открыто/Закрыто, no «В работе»), ids from the API, inline support reply preview kept; bottom nav not shown (pushed screen).
Status: VISUAL_VERIFIED (headless, single documented round).

## Second-round independent audit (2026-12-22) — README #43, ref `11.09.52 (10).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), harness `P7 profile destinations`.

Round 2a (before) discrepancies: major — status colour semantics inverted vs the reference: «Открыто» rendered in the amber `pending` token while the reference shows Открыто as the blue/indigo chip (amber is the «В работе» state). major — cards ~30 % taller than the reference (28 u padding, 96 u icon tile, 32 u radius, heavy border). minor — chevron is top-aligned (ref centred); message text 28 u vs ~26 u.
Fix: open appeals use `ZStatusKind.confirmed` (design-system indigo chip), closed keep `success`; card radius 22 u, 55 % alpha border, padding 22x20 u, tile 84 u / icon 44 u, message 26 u.
Round 2b (after): chip hues, card proportions and tile size match; remaining deltas are recorded deviations.
Kept deviations: (1) the «В работе» tab/chip is absent — the support API has only open/answered, an in-progress state would be invented; (2) badge keeps its icon next to the label (design-system accessibility rule: colour never carries status alone) whereas the reference chip is text only; (3) inline «Ответ поддержки» block under the card is real API data (`reply`) the reference does not show; (4) the reference mock shows the bottom navigation, here the screen is pushed from Support and Back returns there; (5) ids are the real short request ids, not `#Z-58291` mock numbers; (6) chevron stays top-aligned so it does not float away from the title when a reply is expanded.
Status stays VISUAL_VERIFIED (2 rounds).
