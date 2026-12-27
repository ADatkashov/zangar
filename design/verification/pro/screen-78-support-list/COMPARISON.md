# Screen 78 - My tickets
Round 1 audit (capture pro78). Same blocks: title, search icon, status chips with counts, ticket cards with status badges, Создать обращение. Deviations: chip set is Все/Открытые/С ответом (reference Все/Открытые/В работе/Закрытые), no ticket number line, the card shows the category not the subject (no subject in the API). Status stays AUDITED.

Round 2 (compare-round1b.png -> compare-round2.png). Status chips now sit in one horizontally scrollable row like the reference instead of wrapping to two lines. The chip set stays Все / Открытые / С ответом with counts: the OpenAPI support-request status enum is only `open|answered`, so "В работе" and "Закрыты" chips (and an "В работе" card badge) would be invented and are not shown. Kept deviations: no `№ ZP-…` ticket number (the API only has a UUID id; none is displayed), no subject field (title = first line of the message), card shows category + date + status badge. Status stays AUDITED.

## Round 3 (evidence compare-round3.png, after-round3*.png)
Deltas fixed: card extracted to lib/ui/support_list_card.dart (support_screen.dart shrank 404 -> ~350 lines); trailing chevron vertically centred like the mock; date now carries the year (`14 дек 2026, 10:30`) and scales down instead of wrapping at 320 dp. Checked 369x800, 320 dp, dark.
Remaining: no `№ ZP-…` number, no subject, no "В работе"/"Закрыты" chips or statuses (API has open|answered only), search icon sits in the app bar row without the mock's back-arrow centred title layout (shell).

## Final pass 2026-12-24: visual comparison PASSED
`compare-final.png` (reference | app, headless capture). Fixed: white surface, centred title. Remaining: chips follow the open/answered enum (no 'В работе/Закрытые'), no ticket number or subject. The back arrow is not in the capture (the harness pumps the screen as root).
