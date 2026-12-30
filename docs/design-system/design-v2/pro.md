# ZANGAR Pro: Design V2 gap audit

Source: `design/home-services/pro/v2/ZANGAR_Pro_Design_V2.html` (both directions), rendered at 390x844, light and dark,
with all pages, sheets, states and order stages. Figma frames were compared from section exports of page `03 — Pro`
(downscaled, so verdicts are about composition, not pixel accuracy). Per-record result: [pro.json](pro.json).

## Counts

| Verdict | Beauty | Home Services | Total |
|---|---|---|---|
| same | 0 | 0 | 0 |
| minor | 8 | 21 | 29 |
| rework | 8 | 17 | 25 |
| no-v2 | 11 | 49 | 60 |
| no-reference | 0 | 1 (PR-HS-004) | 1 |
| Total | 27 | 88 | 115 |

114 records have a Figma frame. PR-HS-004 has no reference, frame or screen (the account is created by Keycloak at first
sign-in; PR-HS-005/007 are the first-run state), so no frame is recommended.

## What differs most

1. Order and visit detail (HS 021, 024, 025, 029, 031-033; BE 005-008, 010): frames use a horizontal stepper; V2 and the
   app use a summary card, a vertical «Ход работы» timeline, then address or salon and «Управление».
2. Order lists and calendar (HS 016, 018, 057, 058): no direction switch or search; old card layout.
3. Dashboards (BE 001, HS 011, 013, 014): old composition. HS 010 lacks quick actions, the week chart and upcoming time.
4. HS 073 shows password change, 2FA and sessions, which the product does not have.
5. No dark frame exists for any record, although the frames' fills are bound to variables with Light/Dark modes.
6. The logo is a «Лого» placeholder (HS 001, 002); several HS frames have «Иллюстрация: …», map or image placeholders.

Home Services V2 is already in the app (`docs/evidence/home-services/pro-v2/`), so the frames lag the code there.
The 27 Beauty records have an empty `flutter` list and `NOT_IMPLEMENTED` blockers in `screens.json`, but screens exist in
`apps/zangar_pro/lib/beauty/`; the registry is stale. `pro.json` gives the file mapping.

## Token deltas (V2 prototype against `tokens.json` Pro theme)

Page, card, ink, outline, soft, accent and dark accent match exactly.

| Item | V2 | Tokens / app |
|---|---|---|
| Muted text, light | `#777187` (4.38:1 on page, below AA) | `#625C72` (5.98:1). Keep the token |
| Solid primary button, selected day and chip | `#452DB6`, white text, both themes | `primary` `#4C32BF` / `#B9A9FF`; `ZV2.primary` is a Dart constant outside `tokens.json` |
| Success (light / dark) | `#177954` on `#E5F6EC` / `#A0E6BD` on `#20493B` | `#065F46` on `#ECFDF5` / `#6EE7B7` on `#0B3B2C` |
| Warning | `#955B0B` on `#FFF0D8` / `#FFCC83` on `#493B23` | `#92400E` on `#FFFBEB` / `#FBBF24` on `#3A2A08` |
| Danger | `#B64659` on `#FDE9EE` / `#FF9AAF` on `#4D293B` | `#B91C1C` / `#EC7C8A`; `ProPalette` hardcodes the V2 tints |
| Online hero | gradient `#115B46` `#19865E` `#38A47F` | app-local `ProPalette`; frames use a flat green |
| Income/rating hero | gradient `#291962` `#5639B2` `#7251D1` | equals the Client banner tokens; no Pro token |
| Beauty accent | appointment left border `#BA729D` (home `#7459D7`) | no token |
| Radii | card 17, button 13, item/quick 15, tile 14, input 12, pill 8, hero 20, sheet 25 | 8, 12, 16, 18, 24, pill; `ZV2` has 17 and 13 |
| Type | Inter only; title 23, section 17/800, button 13/750, metric 23, nav 10 | Manrope headings with Inter fallback; theme button 16 |
| Sizes | button min height 44 | button 52, min target 48. Keep 48 as minimum |

## Conflicts that need the owner

1. Payment in Beauty: V2 lets the specialist press «Подтвердить прямую оплату»; the Beauty Pro references say the salon
   takes and confirms payment. Also V2 «Подтверждённый доход» (client payments) against salon-calculated reward.
2. Client identity in Beauty Pro: V2 shows client name and avatar; the Pro references show «Клиент салона». The
   2026-12-29 decision names the salon; does it cover the specialist? (Source of the decision: project memory.)
3. Reschedule, cancel and support ticket: V2 uses bottom sheets that act directly; the app and frames use full screens
   that send a request (HS 036, 077, BE 013). Pro has no authority to move a company's order.
4. Workspace choice: V2 segmented switch on every screen against the sheet in BE 027. The app shows the switch only to
   accounts with both directions; keep that.
5. Sample data with no API (price on order cards, weekly income, reply to review, «Заблокировать время», photos in
   chat): frames should show the honest variant, or the backend work must be scheduled.
6. Typeface: V2 is Inter only; app and Figma use Manrope headings. Recommendation: keep Manrope.

Security rules override the picture: 6-digit OTP, no password or password-grant flows.

## Shared components needed

The Components page already has most sets. Screens instance mainly Button, icons, Avatar, Switch and chat parts; nav,
headers, cards, rows, pills and metrics are local frames.

| V2 element | Figma component to use or add | Flutter today |
|---|---|---|
| Bottom bar, 5 tabs | BottomNavigation (Pro variant) | shell navigation bar |
| Root and pushed headers with bell | AppBar | `V2BackHeader`, `ProPushHeader` |
| Direction switch and day/week/month | add SegmentedControl | `ProDomainSwitch` |
| Availability, income and rating hero | AvailabilityCard; add GradientHero | `V2Hero`, `AvailabilityHero` |
| Metric 2x2 | StatCard | `V2Metric`, `V2MetricGrid` |
| Order/visit card | OrderCard, BookingCard | `job_card.dart`, `VisitCard` |
| Status pill | StatusBadge, OrderStatus | `V2Chip`, `pro_status_pill.dart` |
| Row with icon tile and chevron | ListItem | `V2Item`, `V2IconTile` |
| Vertical work timeline | Timeline, TimelineStep | `job_progress.dart` |
| Summary card with client row | add DetailSummaryCard | `job_summary_head.dart` |
| Timeline appointment with time gutter and free slot | ScheduleGrid; add AppointmentRow | `schedule_time_rail.dart` |
| Day strip | DayCell | `schedule_week_strip.dart` |
| Week chart | Chart | `WeekChart`, `week_bars.dart` |
| Quick-action grid | add QuickAction | none found as shared |
| Search and filter chips | SearchField, Chip | app-local |
| Review card | ReviewCard, Rating | `review_card.dart` |
| Sheet with fields and actions | BottomSheet | `profile_sheets.dart` |
| Note, empty, error, offline, skeleton | add Note; EmptyState, ErrorState, OfflineState, Skeleton | `V2Note`, `V2Empty`, `load_error_state.dart` |

`components.json` should be checked before adding any of the «add» items in Flutter.

## V2 screens and flows without a registry record

- Home Services «Доход» tab (`lib/ui/income_screen.dart`, a main navigation destination).
- Home Services order chat (`lib/ui/job_chat.dart`, `job_chat_route.dart`).
- Sheets: block time, reply to review, cancel order. (Reschedule and ticket map to HS 036 and 077.)
- Beauty: settings (`lib/beauty/settings_screen.dart`), security, photos and materials, support, and the support and
  reply sheets. Login and OTP are shared with HS 002/003.
- Dark variants of every screen.

Prototype-only controls (device preview, demo reset, state switches, «Все разделы», «Вход / OTP» row) are not product
screens.

## Records without a V2 screen

For the 60 `no-v2` records the earlier reference stays valid: keep the working function and apply V2 tokens and shared
components. The largest groups are estimates (HS 038-045), photo capture and completion (HS 047-055), profile, security
and support details (HS 067-080), and Beauty add-on, late, no-show, profile edit, portfolio, services, schedule and
invite. PR-HS-004 is the only record with no reference; the app offers nothing beyond the Keycloak account creation.
