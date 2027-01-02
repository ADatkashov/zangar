# Client: Design V2 gap audit (2026-12-30)

Per-record results are in `client.json`: 99 registry records (registry `id`, V2 source, screenshot, Figma node,
Flutter files, verdict, note). Sources: `design/home-services/client/v2/`, `design/beauty/client/`, owner images of
2026-12-29, Figma `7kPoFF8gwuCOJSOe2rkZzU` page `01 — Client`. Screenshots under `/tmp/.../scratchpad/v2/client/`
are temporary; re-render from the HTML. Frames were compared by eye on section renders, not pixel-diffed; V2 was
rendered in light and dark, the frames exist only in light. No Flutter screenshots were taken.

## Counts

| Direction | same | minor | rework | no-v2 | no-reference | total |
|---|---|---|---|---|---|---|
| Beauty | 24 | 18 | 0 | 0 | 0 | 42 |
| Home Services | 0 | 13 | 22 | 17 | 0 | 52 |
| Platform | 0 | 2 | 2 | 0 | 1 | 5 |
| Total | 24 | 33 | 24 | 17 | 1 | 99 |

95 records have a Figma frame; CL-HS-050 (collage) and CL-PF-003..005 do not.

## Token deltas (V2 vs `tokens.json` and the app theme)

`theme.client.color` mostly matches V2 (page, ink, accent, soft, card, border, banner gradient, both modes).

| Item | V2 light / dark | Repository |
|---|---|---|
| Muted text | `#777187` / `#B7B0C6` | `hint`, `navIdle`: `#625C72` light (keep: V2 value is below 4.5:1 on the page colour) |
| Search field | card `#FFFFFF` with line border / `#242133` | `field`: `#EFEDF9` / `#211E30` |
| Primary action | `#452DB6` both | hard-coded `ZV2.primary`, not a token |
| Selected chip, day, slot | `#34217F` both | no token |
| Success/verified | `#177954` / `#74D8AD` | core `successFg` `#065F46` / `#6EE7B7` |
| Material theme (`zangarLightTheme`, used by `app.dart`) | page `#F8F7FC` / `#171522`, accent `#4C32BF` / `#B9A9FF` | core semantic: sand `#FAF7F2` / `#0D0E13`, indigo `#3730A3` / `#B8C4FF`, sand outline |
| Image placeholder | soft `#EFEDF9` | frames use sand `#EAE6DC` |
| Radius | card 17, hero/direction 19, search and choice 15, button 13-14, icon button 14, sheet 27, pill 8 | tokens 8/12/16/18/24; only `ZV2.cardRadius` 17, `buttonRadius` 13 |
| Type | Inter only: brand 26/900, detail title 25/700, header 20/700, section 18/800, body 13, caption 11-12, nav 10, price 16/850 | `tokens.json` has no typography; Flutter and Figma text styles use Manrope |
| Nav bar | height 66, soft pill behind active icon | component token height 68 |

## Components needed (shared, with Light/Dark variants)

Existing instances in the frames are mostly Chip, Button, Radio, BottomNavigation, StatusBadge; headers, cards and
rows are raw frames.

- App header: brand (wordmark, theme, bell) and page (back, title, city pill)
- City pill and «0% комиссии» pill, search field with filter button, section header with «Все»
- Direction card (Home, Beauty), promo banner, category tile (4-col), quick-choice chip, filter chip, segmented chips
- Service product card (photo, heart, rating, price), salon card (with optional time chips), master card
- Photo cover with round controls and counter; sticky CTA bar (label, amount, button)
- Day strip, time slot, choice row (service, payment method, master), price breakdown rows, info note
- Order card (direction pill, status, footer action), horizontal stepper, provider card, map preview, estimate card
- Bottom sheet (city, filters, login, cancel, reschedule, language, support, address), confirm dialog, toast
- Grouped settings list row, account card, review stars with tag chips
- States: loading skeleton, empty, error, offline
- Bottom navigation: one set, «Сервисы» (not «Услуги»), clipboard icon for Orders

## V2 screens or states without a registry record

- Order chat: frame `41:4520` («CL-HS-CHAT») exists and Flutter has `orders/order_chat.dart`.
- Order in progress (map, stepper, chat/call) as its own screen; CL-HS-011 is only the history.
- Home checkout as one screen; login sheets; Home filter, route (2GIS/other maps), reviews, about sheets.
- Notification settings for Home/platform (`account/notification_settings_screen.dart`), inline estimate card,
  cancelled order state, guest profile (`shell/guest_profile.dart`), favourites empty, concept «12 направлений».
- Flutter screens with no record: master, home section, privacy, my reviews, marketing consent, payment history and
  detail, legal document, Beauty invite.

## Conflicts that need the owner

1. Font: V2 and the Beauty references use Inter; Figma styles and Flutter use Manrope.
2. Logo: V2 «ZANGAR» with a diamond, owner images «Z ZANGAR», Flutter draws a Z mark, frames use a star. No logo
   asset file is in the repository; name the real one.
3. City picker: V2 sheet or the earlier owner-selected photo grid (CL-HS-030).
4. V2 uses sheets for login, reschedule, cancel, language, edit profile, add address. Proposed: follow V2 except login
   (ADR-009 native screen) and add address (map is working functionality).
5. Checkout: V2 is one screen, the app has a 4-step flow with map, photos and options.
6. Home Services master chat and location exist in Flutter; the V2 README says call, ETA, route and online presence have
   no data source. Show only what the API returns. Beauty chat has no endpoint: hide it.
7. Onboarding, splash, success, dispute, passkey, saved payment methods, delete account are not in V2: keep them.

## Records without any reference

- CL-PF-004 Universal search: only a `design/super-app/SCREEN_REGISTRY.md` line. Both directions have their own search
  (Home: `/me/catalog/services|masters|companies`; Beauty: `/public/salons?query`); there is no combined endpoint.
- CL-PF-003 and CL-PF-005 also had text-only references but V2 draws them (orders, notifications); Flutter has
  `orders/unified_orders.dart` and `shell/notifications_screen.dart`.

## Stale records found

- CL-BE-001..036 and 039..042 list no Flutter files and say not built; `apps/zangar_client/lib/beauty/` exists (#1036).
  The JSON maps them by file name and a symbol search; that mapping is not a fidelity check.
