# Screen 27 — Notifications center (ref `11.09.50 (4).jpeg`) — headless render
Single compare round (composition matches: back header, day-grouped cards, status icon, title, time, unread dot; gaps are data/contract-driven, as in precedent screens 11/19/22).
Honest deviations: (1) filter chips «Все/Заказы/Сообщения/Акции» not shown — the feed is derived from real booking-status events only; there is no message or promo category in the API, so chips would be dead/fake controls; (2) titles are the service title + real status text, not the ref's marketing copy («Работы выполнены», «Оплата успешно проведена», «Мастер назначен» have no event source); (3) ref shows the bottom nav bar on this tab — here the center is a pushed screen from the bell, Back returns to the previous tab (state preserved); (4) action deep-links (rate/reschedule/message) open the real order screens.
Status: VISUAL_VERIFIED (headless, single documented round).

## Second-round independent audit (2026-12-22) — ref `11.09.50 (4).jpeg` (README #18)
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), headless harness `P7 notifications`.

Round 2a (before) discrepancies: major — rows ~35% taller than the reference (card padding 28 u, icon 96 u, 20 u gaps) so the list shows 4 rows where the ref shows 7; card radius 32 u (ref ~22 u) with a heavy 1.2 px border (ref nearly borderless); group headers too airy. minor — body text 28 u vs ref ~26 u.
Fix (design-system tokens only, no data change): card radius 22 u, border at 55 % alpha, padding 22x20 u, medallion 80 u / icon 44 u, row gap 14 u, group header spacing 14/12 u, body 27 u.
Round 2b (after): density, radii and medallion proportions now match the reference; remaining deltas are the already-recorded honest absences (filter chips, marketing titles, bottom nav on a pushed screen, status bar not part of the headless canvas).
Kept deviations unchanged from round 1. Status stays VISUAL_VERIFIED (2 rounds).
