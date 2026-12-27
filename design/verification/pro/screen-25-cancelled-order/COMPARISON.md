# Screen 25
Reference `WhatsApp Image 2026-12-12 at 22.22.31 (2).jpeg`; headless 450x800 render (not device/DEV). One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audit), not VISUAL_VERIFIED.
Matches: cancelled banner with reason, order card with Отменён pill, service, schedule, address, client, description, return action. Deltas (kept): client shows initials only, no phone or chat (privacy rule); cancel timestamp and structured reason not in the API; cards larger than the mock; materials block is extra real data.

## Round 2 (headless 512x768, 320 dp kk 200 % and dark checked)
Reference `WhatsApp Image ... 22.22.31 (2).jpeg` vs `after-round2.png` (`compare-round2-after.png`).
Round-2 deltas found: white bordered banner with small title (major); reason as inline text line (major); no exit button (major); description/materials follow (kept: real data).
Fixed: red-tinted banner with large red title and icon, separate red-tinted "Причина отмены" block (structured category only), "Вернуться к заказам" outlined button (`job-back-to-orders`), alpha lowered after the first re-capture (tint was stronger than the mock).
Kept: no cancelled-at timestamp, category line, client phone/name or chat button (not in the Pro API; consumer name/phone never reach Pro); reason block sits above the order card, the exit button below the card (scrolls).
Status unchanged: DESIGN_LOCAL_VERIFIED.

## Final pass
Reference vs current headless 512x768 capture (not a device/DEV run): `compare-final.png` (ref | capture | overlay).
PASSED headless visual comparison (with the deviations below).
Fixed (major): reason block moved inside the order card under the address; "Back to orders" pinned at the bottom and visible; description, materials and photo rows are not shown for a cancelled order (not on the reference; photo actions cannot work there); map icon in the address row.
Kept: no cancelled-at time, category, phone or chat (not in the Pro API); status pill instead of the date on the right; date cell above the address (reference has the opposite order, minor).
