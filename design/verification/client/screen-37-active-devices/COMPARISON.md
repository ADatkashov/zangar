# Screen 37 — active-devices (ref `11.09.52 (7).jpeg`) — headless render
Composition matches (lead, device cards, end-all button). Deviations: real Keycloak sessions show IP/client/last-seen, not device model/city (not in the API); «Текущее» chip shown as «Сейчас»; end-others button label differs; no bottom info note.
Status: VISUAL_VERIFIED (headless, single documented round).

## Second-round independent audit (2026-12-22) — README #40, ref `11.09.52 (7).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), harness `P8`.
Round 2a (before) discrepancies: major — the «Не узнаёте устройство?» note was missing; major — the «Завершить все остальные» CTA was a list item instead of the bottom-pinned primary button of the reference; major — the current session was not marked (reference: accent-bordered card + «Текущее» chip) and its title was the word «Сейчас»; minor — cards 30 % taller (36 u radius) and no lilac device tile.
Fix: shared `_Note` with new string secDevicesNote (RU/KK/EN); CTA pinned under the list (only when more than one session); current card on the `tile` fill with accent border and the «Сейчас» chip next to the real IP; 22 u radius, 76 u tile, 25 u detail lines.
Round 2b (after): composition matches the reference (cards, note, bottom CTA).
Kept deviations: (1) the reference shows device model, city and «Алматы, Казахстан • дата» — the Identity session API returns only IP, clients, started/last-access, so title is the IP and lines are the real fields (no invented geo); (2) the «⋮» overflow is a plain «Завершить» text action (single real action, confirmation dialog kept); (3) CTA has no power glyph; copy «Завершить все остальные» is the existing localized string.
Status stays VISUAL_VERIFIED (2 rounds).
