# Screen 13 — Checkout address (ref `11.09.49 (4).jpeg`) — headless render
Rounds: 2 (before k2 → k3). Blocker fixed: address row was full-bleed (no side margin) → 37 u padding; section gaps tightened with `ZCheckoutSectionTitle.top`.
Kept deviations: map tiles/pin circle are provider-rendered (headless fixture shows a flat map placeholder; the ref's accuracy circle is not drawn — real map plugin decides); locate button icon is the Material glyph; entrance/floor/apartment/comment are empty in the fixture (ref is filled demo data); «Сохранить адрес» default off (privacy: saving an address is an explicit choice).
Status: VISUAL_VERIFIED (headless). Navigation: Back pops to details with the draft kept (controller state); unsaved-changes warning OPEN.
