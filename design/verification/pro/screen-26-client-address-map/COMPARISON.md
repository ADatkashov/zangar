# Screen 26
Reference `WhatsApp Image 2026-12-12 at 22.22.32 (1).jpeg`; headless 450x800 render (not device/DEV). One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audit), not VISUAL_VERIFIED.
Matches: order summary, map with route chip, address with copy, client row, comment, Построить маршрут. Deltas (kept): headless test has no map tiles (grid placeholder) so no street labels/route polyline; no layers/locate buttons beyond compass and zoom; no chat; no district line (no API field); app logo header is the shell's, title row differs.

## Final pass
Reference vs current headless 512x768 capture (not a device/DEV run): `compare-final.png` (ref | capture | overlay).
NOT fully passed: layout matches, the map itself is NOT visually verified (headless capture draws a grid placeholder; no DEV frame of this screen).
Fixed (major): brand header and back row (AppBar had no brand lockup); "Build route" pinned at the bottom; (minor) slot range in the order card, tighter gaps.
Kept: no layers button (SDK), no house pin, no district line, no chat, no "..." menu, no bottom navigation. Ref 27 stays merged into this screen.
