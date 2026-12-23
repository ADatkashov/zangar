# Screen 36 — passkeys (ref `11.09.52 (6).jpeg`) — headless render
Composition: lead, credential card with remove. Deviations: no «Добавить Passkey» button (registration is a Phase-2 browser-flow step, no SDK support — never a dead control); no info note, device model/date/«Текущее» chip (credential label only in contract); delete replaces the ⋮ menu.
Status: VISUAL_VERIFIED (headless, single documented round).

## Second-round independent audit (2026-12-22) — README #39, ref `11.09.52 (6).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), harness `P8 standalone payments, security, favorites`.
Round 2a (before) discrepancies: major — the explanatory note card («Passkey позволяет входить…») was missing; major — the list was a bare row without the «Мои Passkey  N» card header; minor — key glyph without the lilac tile of the reference row.
Fix: static note (new strings secPasskeyNote, RU/KK/EN) in the shared `_Note`; card header «Мои Passkey» with the real count; row leading tile 76 u on the `tile` token.
Round 2b (after): composition (lead, card with header + row, note) matches.
Kept deviations: (1) «Добавить Passkey» button and the «Текущее» chip / «⋮» menu of the reference are absent — registering a passkey needs the browser/Credential Manager flow that is Phase 2 (no SDK support), so a button would be dead; the credential list has no «current device» field, so a chip would be invented; delete stays as the real trash action with confirmation; (2) the reference lead glyph is a shield-with-key, here the fingerprint Material glyph; (3) device name/«Добавлен …» come from the credential label/createdAt only when the server returns them (fixture has no createdAt).
Status stays VISUAL_VERIFIED (2 rounds).
