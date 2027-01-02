# ZANGAR Control: Design V2 gap audit (2026-12-30, read only)

Per-record data: `control.json`. Source: `design/home-services/control/v2/ZANGAR_Control_Design_V2.html` (covers both
directions). Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page `04 — Control`.

## Counts

150 records: 34 minor, 43 rework, 58 not in V2, 15 without any reference image, 0 same. 135 have a Figma frame.
33 frames were looked at; the other verdicts rest on frame name, size and layer counts.
"minor" = content composition can stay, only shell and tokens change. "rework" = composition, controls or data differ.

## Differences common to every Figma frame

- Old palette: page `#FAF7F2`, primary `#3730A3` (Semantic collection), not V2.
- Old shell: sidebar without Модерация, Feature Flags, Журнал аудита, Уведомления, Безопасность; direction filter
  "Все / Home Services / Beauty" in the top bar (V2: segmented "Дом и ремонт / Красота" under the page header).
- 1440 px only: no phone frames (V2 phone: bottom bar Обзор, Заказы, Проверка, Клиенты, Ещё) and no dark frames.
- Flutter already carries the V2 shell (`control_sidebar.dart`, `DomainSwitch`, `control_theme.dart`); Figma is behind
  the app.

## Token deltas (V2 vs `tokens.json`)

| Role | V2 light / dark | tokens.json |
|---|---|---|
| page | #F8F7FC / #171522 | semantic #FAF7F2 / #0D0E13; `theme.client.page` matches |
| ink | #201C31 / #F9F8FF | semantic #1A1C1E; client matches |
| muted | #777187 / #B7B0C6 | client hint #625C72 (keep: V2 light value is below 4.5:1 on the page) |
| line, card, soft, accent | #E7E4EE #FFFFFF #EFEDF9 #4C32BF / #383349 #242133 #322947 #B9A9FF | match `theme.client` |
| primary button | #452DB6, white, both modes | only hardcoded `ZV2.primary` |
| status good / warn / bad | #E5F6EC+#177954, #FFF0D8+#955B0B, #FDE9EE+#B64659; dark #20493B+#A0E6BD, #493B23+#FFCC83, #4D293B+#FF9EAF | different success/pending/danger values |
| heroes | home #291962 #5639B2 #7251D1; beauty #6E2E60 #9B4E82 #BC749B | hardcoded in `control_palette.dart` |
| sidebar | 160deg #2F1A72 to #271853 | hardcoded in `control_sidebar.dart` |
| radius | card 17, hero 20, item 15, button 13, field 12, search 14, chip 99, sheet 25, pill 8 | 8/12/16/18/24; button radius 12 |
| type | Inter; h2 23, h3 16-17 800, body 13-14, small 12, tiny 10, metric 23 | app theme: Manrope headings, sizes 24/18/16/14/13 |
| size | button 44, icon button 40, sidebar 205 | button 52, minTarget 48, Flutter sidebar 252 |

Missing in tokens: a `theme.control` set (Control borrows the client one through `ZHomeColors`), heroes, sidebar,
V2 radii.

## Conflicts needing the owner

1. Sign-in: Figma HS-001 has e-mail + password fields; V2 shows phone + SMS code; the app follows ADR-009 (6-digit
   phone OTP on DEV, Keycloak password + TOTP in the browser for production). Recommended: keep Identity, restyle.
2. Actions V2 offers without a Control API: create order/booking, assign or change specialist, add branch.
   Recommended: leave them out.
3. Actions V2 hides for Control but the app supports: cancel and reschedule order. Recommended: keep.
4. Figma controls without an API: add client, create feature flag, add role / save permission matrix, other admins'
   sessions, number search and export of Beauty appointments. Recommended: remove from frames.
5. V2 has no screens for Marketing, Geography, Home screen management, Infrastructure, settings subpages or an "all
   directions" dashboard. Recommended: keep them with the V2 shell; V2 adds nothing to delete.
6. `design/beauty/control/` (old style) disagrees visually with V2 Beauty. Recommended: V2 for style, the Beauty set
   for content.
7. V2 muted colour and 40 px icon buttons miss our accessibility minimums. Recommended: keep #625C72 and 48 px targets.

## Shared components V2 needs

Sidebar (with gradient) and phone bottom bar; page header (back, title, bell); direction segmented switch; gradient
hero (platform, home, beauty, rating, income); metric card; list item (icon tile or avatar, title, subtitle, pill or
chevron); order card; desktop table; status pill (neutral, good, warn, bad); search field; filter chips; buttons
(primary, secondary, danger) and icon button; quick-action tile; week bar chart; upcoming-time row; vertical stage
timeline; chat bubble; note; dialog / bottom sheet with form fields; switch row; calendar day strip; empty, error,
offline and skeleton states; toast; map placeholder; OTP field.

## V2 screens or parts without a registry record

Unified moderation queue (`moderation_screen.dart` exists), notification inbox (`notifications_screen.dart`), profile /
"Ещё" (`profile_screen.dart`), own security and sessions (`security_card.dart`), calendar (`schedule`, not in the
Control menu), new order dialog, staff and operator add dialogs, review reply dialog, support ticket dialog, and
loading / empty / error / offline states for the Home direction (registry has them for Beauty only).

## Registry problems found

- Beauty records (CT-BE-*) list no Flutter files and say "Beauty screen matrix status BLOCKED", but
  `apps/zangar_control/lib/beauty/` implements most of them (mapping in `control.json`). Flags (HS-113, BE-026) and the
  event centre (HS-007) also have code.
- CT-HS-026 is titled "list" but its frame is the applications table (copy of HS-027). HS-018 and HS-020 frames have
  identical layer counts and both show staff; there is no company card frame.

## Records without any reference (frame still to be designed)

CT-HS-010..017, 019, 021..024, 035, 056. All have app code; what each offers is in the `note` field of
`control.json`. None has a Figma frame.

## Renders

`/tmp/claude-0/s/150774398508/scratchpad/v2/control/` (344 PNG: desktop 1440 and phone 390, both directions, light and
dark, modals and states; temporary). Script: `shot_control.js` one folder up.
