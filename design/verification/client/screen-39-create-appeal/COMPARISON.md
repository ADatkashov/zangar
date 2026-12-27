# Screen 39 — create-appeal (ref `11.09.52 (9).jpeg`) — headless render
Composition matches (topic selector, description 0/1000, attachments up to 5, info note, send). Deviations: topic list is the real server category set; no demo attachments; file types JPG/PNG up to 10 MB (no PDF — upload contract is images only); info note states the honest no-push status.
Status: VISUAL_VERIFIED (headless, single documented round).

## Second-round independent audit (2026-12-22) — README #42, ref `11.09.52 (9).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` (ref | before), `round2-after-reference-vs-implementation.png` (ref | after), harness `P7 profile destinations`.
Round 2a (before) discrepancies: major — the description placeholder started ~45 px further right than the label/text edge (default `InputDecoration` content padding inside an already padded card), so the placeholder and typed text were visibly misaligned with the reference; minor — 32 u radius / 1.2 px border on selector, textarea and note block vs ~24 u; selector padding 28 u.
Fix: `isDense` + zero content padding on the description field; radius 24 u and 55 % alpha border; selector padding 22 u.
Round 2b (after): placeholder/label alignment, field proportions and note block match the reference.
Kept deviations: (1) the «Добавить файл» tile is a solid accent-bordered tile, the reference tile is dashed — the shared dashed `ZAddPhotoTile` uses a plus glyph and a fixed `add-photo` key, which would change the established look and test keys of this screen; recorded minor; (2) demo thumbnails with the × badge are not shown because the harness has no photos; real thumbnails come from `_draftThumb`; (3) hint line says «Фото или скриншоты (JPG, PNG, до 10 МБ)» — no PDF/documents, the upload contract is images only; (4) info note states the honest no-push status instead of «отправим уведомление»; (5) topic list is the real server category set («Заказ» vs «Проблема с заказом»); (6) send glyph is the filled Material send icon.
Status stays VISUAL_VERIFIED (2 rounds).
