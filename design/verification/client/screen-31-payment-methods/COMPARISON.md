# Screen 31 — Payment methods (ref `11.09.50 (7).jpeg`) — headless render
Single round; composition matches (primary method card with check, «Другие способы» list, «Добавить карту», «История платежей», «Ваши платежи защищены»).
Honest deviations: no brand logos/Apple Pay/Google Pay rows (DEV mock provider only — neutral glyphs, no faked marks); «Автоплатежи» row not shown (no recurring-payment service); real delete (trash) action per method added; DEV disclaimer line kept (real money is not charged); primary ring slightly heavier than the ref — minor.
Status: VISUAL_VERIFIED (headless). Real provider/card tokenisation is owner-gated (BLOCKERS: payments).

## Second-round independent audit (2026-12-22) — README #21, ref `11.09.50 (7).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), harness `P8 standalone payments, security, favorites`.
Round 2a (before) discrepancies: major — method rows, primary card, history row and the «Ваши платежи защищены» block were ~25 % taller than the reference (24/26 u vertical padding, 30 u card padding, 96 u shield medallion, 32 u radius); minor — section headings 34 u (ref ~32 u), 36 u gap before «Другие способы».
Fix (payment_methods_screen only; the shared `paymentCardDecoration` used by screen 23 is untouched): radius 24 u, row padding 18 u, protected block padding 24 u / medallion 80 u, headings 32 u, 28 u group gap.
Round 2b (after): vertical rhythm and block proportions match the reference.
Kept deviations: (1) brand logos, Apple Pay / Google Pay rows and the «Автоплатежи» row are absent (DEV mock provider only, no recurring-payment service; no faked marks); (2) radio rings on «Другие способы» are absent — the payments contract has `isDefault` read-only, there is no set-default endpoint, so a ring would be a dead control; (3) per-method trash action and the DEV disclaimer line are real additions; (4) the primary ring is slightly heavier (1.6 px accent) than the reference.
Status stays VISUAL_VERIFIED (2 rounds).
