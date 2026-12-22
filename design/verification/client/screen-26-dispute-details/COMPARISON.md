# Screen 26 — Dispute details (ref `11.09.50 (3).jpeg`) — headless render
Rounds: 2 (t0 → t1). Fixed: page background was the theme default (beige) → design page colour.
**NOT conformant yet (major, structural):** the implementation is a real two-way message thread (bubbles, inline composer with camera/gallery, send), while the ref is a read-only transcript list with avatars/role labels and a single «Добавить сообщение» button. Header card shows dispute reason instead of the service photo/title (fixture category). Order photos strip («+2») and master/support avatars are not rendered (no such fields).
Decision: functional thread is kept for now (backend supports messaging, security/business rules win); rebuilding the transcript to the ref (avatar rows, role labels, «Добавить сообщение» opening the composer) is the next step for this screen. Status stays UI_IMPLEMENTED, not VISUAL_VERIFIED.
Navigation: from order history; Back pops; cancel dispute asks confirmation.
