# Screen 38 — support-hub (ref `11.09.52 (8).jpeg`) — headless render
Composition matches (lead, three action cards). Honest absence: «Быстрая помощь» (call / WhatsApp / email tiles) — no verified support contact channels are configured, so tiles would be dead/fake; «Частые вопросы» opens the real FAQ.
Status: VISUAL_VERIFIED (headless, single documented round).

## Second-round independent audit (2026-12-22) — README #41, ref `11.09.52 (8).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), harness `P7 profile destinations`.
Round 2a discrepancies: minor — action cards 32 u radius, 30 u padding, 96 u tile with a heavy 1.2 px border vs the softer ~24 u cards of the reference; lead medallion/line and card order match. major (kept, honest absence) — the «Быстрая помощь» row (Позвонить / Написать в WhatsApp / Написать на email) is not shown: no verified support phone, WhatsApp number or mailbox is configured in the client contract or `AppConfig`, so the tiles would be dead controls or invented contacts. It becomes buildable as soon as the owner supplies the channels (tel:/wa.me/mailto: launch via the existing url launcher seam).
Fix: card radius 24 u, 55 % alpha border, padding 24 u, tile 88 u.
Round 2b: card proportions and rhythm match; the screen's only remaining delta is the recorded absence.
Status stays VISUAL_VERIFIED (2 rounds).
