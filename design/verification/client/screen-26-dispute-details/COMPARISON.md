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

## Transcript rebuild (2026-12-22, headless harness `test/design_shots_test.dart` P13) — `headless-before-2026-12-22.png` / `headless-after-2026-12-22.png`
Round 1 (after1): cards + transcript rows + «Добавить сообщение» implemented; round 2 (after2): bubble text 30→28, seed extended with creation message (5 photos), specialist and support rows to exercise «+N», role label, hoisting. Reference opened and compared side by side each round.
| # | Element | Reference | Implementation after | Severity / status |
|---|---|---|---|---|
| 1 | Section grouping | description card (title, field, photos) and messages card | same two white rounded cards (design-system tokens) | fixed |
| 2 | Header status chip | red «Спор открыт» | danger-token red chip for open (resolved/rejected/cancelled keep their colours; text follows real state) | fixed |
| 3 | Header content | thumbnail, title, order no | thumbnail when the order has an image, title, order no; reason moved into the description card | fixed (thumbnail absent only when the order has no image) |
| 4 | Evidence photos | 3 thumbs + «+2» | first 3 + «+N» tile, each opens the viewer; fed by the creation message photos when its body equals the description (that row then yields to the description card) | fixed (real data) |
| 5 | Messages | left rows: avatar, name, role label, time right, full-width soft bubble | same rows; every author left-aligned; «Вы» / «Мастер» / «Поддержка ZANGAR» | fixed |
| 6 | Actions | «Добавить сообщение» primary + «Отменить спор» | primary button reveals the existing composer (camera/gallery/send, same controller); «Отменить спор» with confirmation; closed thread keeps the info note | fixed |
| 7 | Avatars | real profile photos, verified tick, master name «Ерлан С.» | neutral role icon avatars; no tick; master row shows «Мастер» only | kept: thread/profile contract carries no avatar, name or verification fields (no invented data) |
| 8 | Timestamps | «Сегодня, 19:12» | «12 декабря, 19:12» (shared date helper, no today/yesterday wording) | minor, kept |
| 9 | Status icon in chip | none | icon + text (colour never carries status alone, TOKENS rule) | minor, kept |
| 10 | Composer | n/a (button only) | opens docked behind the button; two-way thread kept (security/business rules win) | kept |
Photo thumbnails render as retry tiles in the headless capture only because the fake photo loader has no bytes.
