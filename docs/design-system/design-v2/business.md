# Business: Design V2 gap audit (2026-12-30)

Per-record results: [`business.json`](business.json). Read-only audit: no Figma or app code was changed.
Sources: `design/home-services/business/v2/` rendered for both domains, both themes, pages, sheets and states
(screenshot paths in the JSON point into the auditing session's scratchpad and are temporary; re-render from the HTML),
`design/beauty/business/`, the Figma page `02 — Business`, `apps/zangar_business`.

## Summary

| | records | same | minor | rework | not in V2 | no reference |
|---|---|---|---|---|---|---|
| Home Services + platform (`BZ-HS-*`) | 68 | 0 | 0 | 23 | 45 | 0 |
| Beauty (`BZ-BE-*`) | 41 | 0 | 1 | 25 | 15 | 0 |
| Total | 109 | 0 | 1 | 48 | 60 | 0 |

- All 109 records have a Figma node and at least one reference.
- Figma lags both V2 and the app. Its frames follow the older references: gradient header with a logo block, no domain
  control, old bottom navigation, image placeholders. The app already implements V2 (PR #1032). Build the frames from
  the V2 prototype and the app captures in `docs/evidence/home-services/business-v2/` and `docs/evidence/beauty/business/`.
- The 60 records V2 does not draw keep their content, but still need the V2 header, navigation, cards and buttons.
- V2 navigation replaces both old sets: Сегодня, Заказы (Beauty: Записи), Календарь, Команда, Профиль.
- The registry is stale for 11 Beauty records marked `REFERENCE_IMPORTED` with no Flutter path although a screen
  exists: BE-002, 003, 004, 011, 012, 015, 019, 025, 035, 036, 038.

## Token deltas

V2 values against `tokens.json` (`theme.business` plus inherited `semantic`). `theme.pro` already holds most V2 values;
Business should reuse them through one shared V2 theme instead of adding copies.

| Role | V2 light / dark | Current Business light / dark |
|---|---|---|
| background | `#F8F7FC` / `#171522` | `#F8F7FC` / `#0D0E13` |
| card | `#FFFFFF` / `#242133` | `#FFFFFF` / `#171922` |
| ink | `#201C31` / `#F9F8FF` | `#1A1C1E` / `#E2E4F7` |
| muted | `#777187` / `#B7B0C6` | `#6B7280` / `#A8AABC` |
| line | `#E7E4EE` / `#383349` | `#DDD6CA` / `#444756` |
| accent | `#4C32BF` / `#B9A9FF` | `#4C32BF` / `#C4B5FD` |
| soft (primary container) | `#EFEDF9` / `#322947` | `#EFEDF9` / `#4C1D95` |
| success fg/bg | `#177954` `#E5F6EC` / `#A0E6BD` `#20493B` | `#065F46` `#ECFDF5` / `#6EE7B7` `#0B3B2C` |
| warning fg/bg | `#955B0B` `#FFF0D8` / `#FFCC83` `#493B23` | `#92400E` `#FFFBEB` / `#FBBF24` `#3A2A08` |
| danger | `#B64659` (bg `#FDE9EE`) / `#FF9AAF` (bg `#4D293B`) | `#B91C1C` / `#EC7C8A` |

- Primary button: flat `#452DB6` with white text in both themes (`ZV2.primary`, not a token). Business uses the accent.
- Radii: card and metric 17, hero 20, list item 15, icon tile and icon button 14, button 13, input 12, pill 8,
  chip and segment pill 99/12, sheet 25. Tokens have 8/12/16/18/24; 13, 14, 15, 17, 20 and 25 are missing
  (`bizRadius` = 17 is local to `ui/biz_kit.dart`; the Business button theme still uses 18).
- Type (Inter only): screen title 23/800, brand 22/900, metric 23, section 17/800, card title 16, row title 13-14,
  small 12, chip 11-12, navigation 10. The shared theme uses Manrope headlines at 24 and 18, body 16/14/13.
- Spacing: screen padding 15/17, card padding 13, grid gap 10, section top 23.
- Gradients without tokens: home hero `#291962 → #5639B2 (78%) → #7251D1`; Beauty hero
  `#6E2E60 → #9B4E82 (70%) → #BC749B`; calendar edge `#7459D7` (home), `#BA729D` (Beauty); chart `#C6B9ED`, `#6142CE`.
  The app repeats them as literals (`biz_hero.dart`, `beauty_v2.dart`, `app.dart`, `biz_colors.dart`).
- V2 minimum control height is 44; the project minimum target is 48 (keep 48).

## Conflicts that need the owner

1. **Bottom sheets against full screens.** V2 uses short sheets for assign master, reschedule, manual booking, add and
   edit service, add employee and employee profile; the app has full screens with more fields. `AGENTS.md` forbids
   simplifying either way without a reference, and V2 is that reference. Recommendation: keep the full screens where
   they carry functions the sheet lacks.
2. **V2 elements without backend or app screen:** company-side Home Services order creation, breaks in the Home
   Services calendar, clients, branches, «Проверен», reply to review, per-order chat, photo upload, support tickets,
   active sessions. The app shows an honest absence. Decide whether Figma draws them as "planned" or leaves them out.
3. **Contrast.** V2 muted `#777187` on the page is 4.38:1 and the warning pill `#9B650D`/`#FFF0D8` 4.39:1 (the CSS pill
   uses `#955B0B`, which passes); muted fails AA 4.5:1. Recommendation: `#625C72` (already the Client `hint`, 5.98:1).
4. **Fonts.** V2 is Inter throughout; the design system uses Manrope for headlines.
5. **Outdated records.** Dashboard variants B and C (HS-012, 013) and six Client catalog views (HS-057–062) have no
   Business screen. Recommendation: move to `99 — Archive`.

Not a conflict any more: the Beauty README still lists client name and phone as an open privacy decision, but the owner
decided on 2026-12-29 that the salon sees the name and a masked phone (source: session memory note on Beauty launch
decisions).

## Shared components V2 needs

The Figma page `00 — Components` already has most base sets; the Business frames need V2 variants of them.

| V2 element | Flutter today | Figma set |
|---|---|---|
| Brand row «ZANGAR Business» with date and bell | home headers, `beauty_v2.dart` | new (replaces the gradient `AppBar`) |
| Page header: back, title, soft icon button with dot | `BeautyHeader`, `SoftIconButton`, `biz_chrome.dart` | `AppBar`, `IconButton`, `BackButton` |
| Domain control «Дом и ремонт / Красота» | `WorkspaceSegments` | new |
| Bottom navigation, 5 items, soft indicator | `BizNavFrame` | `BottomNavigation` |
| Hero card with ring (home, Beauty, money) | `BizHero` | new |
| Metric tile and row | `Metric`, `MetricRow` | `StatCard` |
| Section title with link | `SectionTitle` | new |
| Card, list row (icon tile or avatar, trailing) | `BizCard`, `BizRow`, `BizRows` | `Card`, `ListItem`, `Avatar` |
| Order/appointment card | `order_tile.dart`, `booking_row.dart` | `OrderCard`, `BookingCard` |
| Status pill (good, warn, bad, neutral) | `BizChip` | `StatusBadge`, `OrderStatus` |
| Primary, secondary, danger buttons, stacked | theme buttons | `Button` |
| Quick action grid (3 columns) | `home_tab.dart` | new |
| Search, filter chips | `BizPills` | `SearchField`, `Chip` |
| Period segments | `BizSegments` | `Tabs` |
| Week day strip, time-rail appointment, free and break slot | `day_strip.dart`, `agenda.dart` | `DayCell`, `ScheduleGrid`, `TimeSlot` |
| Vertical stage timeline | `order_timeline.dart`, `node_stepper.dart` | `Timeline`, `TimelineStep` |
| Weekly bar chart | `money/bars.dart` | `Chart` |
| Bottom sheet with form; confirm sheet | sheets | `BottomSheet`, `TextField`, `Select` |
| Review card, rating hero | `reviews_screen.dart` | `ReviewCard`, `Rating` |
| Chat bubble and composer; photo upload tile | none / `service_photos.dart` | `ChatMessage`, `ChatComposer`, `PhotoEvidence` |
| Note, map schematic, skeleton, empty, error, offline | `BizNote`, shared states | `MapPreview`, `Skeleton`, `EmptyState`, `ErrorState`, `OfflineState` |

## Screens without a registry record

V2 screens (Home Services unless noted): calendar (`ui/calendar_screen.dart`, no Figma frame), company finance
(`ui/payments_screen.dart`), company reviews (`ui/reviews_screen.dart`), security (`shell/security_screen.dart`),
settings (inline in the profile), clients, branches, per-order chat, photos, support ticket sheet, new order, block
time and cancel sheets; for Beauty the orders list «Записи» (`beauty/calendar/bookings_tab.dart`) and app settings
(`beauty/settings_screen.dart`); the generic loading, empty, error and offline states. The prototype also contains
moderation and audit pages shared with Control; Business navigation does not expose them.

App screens with no record and no V2 drawing: `ui/payment_settings_screen.dart`, `ui/payment_sheets.dart`,
`ui/estimate_edit_screen.dart`, `ui/service_edit_screen.dart` and `ui/service_form_screen.dart` (check against HS-042),
`ui/service_stats_screen.dart` (check against HS-041), `ui/employee_toggle_sheet.dart` (check against HS-056/067),
`ui/support_dialog.dart`, `beauty/beauty_shell.dart` (navigation only).

Figma also holds 16 Beauty empty, error, offline and loading frames that are not registry records.
