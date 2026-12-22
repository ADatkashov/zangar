# Screen 26 — Dispute details (ref `11.09.50 (3).jpeg`) — headless render
Rounds: 2 (t0 → t1). Fixed: page background was the theme default (beige) → design page colour.
**NOT conformant yet (major, structural):** the implementation is a real two-way message thread (bubbles, inline composer with camera/gallery, send), while the ref is a read-only transcript list with avatars/role labels and a single «Добавить сообщение» button. Header card shows dispute reason instead of the service photo/title (fixture category). Order photos strip («+2») and master/support avatars are not rendered (no such fields).
Decision: functional thread is kept for now (backend supports messaging, security/business rules win); rebuilding the transcript to the ref (avatar rows, role labels, «Добавить сообщение» opening the composer) is the next step for this screen. Status stays UI_IMPLEMENTED, not VISUAL_VERIFIED.
Navigation: from order history; Back pops; cancel dispute asks confirmation.

## DEV round (2026-12-22, run 51000752763, real resolved dispute) — `dev-vs-reference-2026-12-22.png` (ref left, DEV emulator right)
| # | Element | Reference | DEV render | Severity |
|---|---|---|---|---|
| 1 | Sections | white rounded cards: header, description+photos, messages | flat sections on the page background | major |
| 2 | Header card | service photo + service title + order no + red «Спор открыт» chip | order thumbnail + title + reason + green «Решено» badge (real data; status text follows the real dispute state) | minor (data-driven) |
| 3 | Stepper | filled first step, rest empty | all four steps filled (dispute resolved) | none (real state) |
| 4 | Evidence photos | 3 thumbnails + «+2» | not shown (resolved dispute has none; open-dispute photos exist in the API) | minor |
| 5 | Messages | every message left-aligned with avatar, name, role label, time right | own message right-aligned bubble, support with avatar; no role label for the master | major |
| 6 | Actions | «Добавить сообщение» (primary) + «Отменить спор» | closed thread: info note «переписка завершена»; open thread: docked composer | major (kept: functional two-way thread, security/business rules win) |
Real DEV data renders correctly; the remaining gaps are structural (card grouping, transcript rows, action buttons). Status stays UI_IMPLEMENTED until the shared thread view is rebuilt to the transcript layout without regressing screen 41.
