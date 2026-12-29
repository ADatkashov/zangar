# ZANGAR Control, Beauty direction: visual comparison

Reference: `design/home-services/control/v2/ZANGAR_Control_Design_V2.html` (primary), rendered in Chromium with
`device('desktop'|'android'); domain('beauty'); go(<page>)` (`reference/`, 1440x900, including the prototype's own side
panels). `design/beauty/control/` stays the source for the flows V2 does not show (salon card, appointment card).
Implementation captures are widget captures (`apps/zangar_control/test/beauty_shots_test.dart`, fixtures from
`test/support/beauty_fake.dart`, no live backend): `round1/` first pass, `final/` after fixes, 1440x900 and 390x844.
Regenerate with `ZANGAR_SHOTS`, `ZANGAR_FONTS`, `ZANGAR_DESIGN_FONTS` set and
`flutter test test/beauty_shots_test.dart`. There is no authenticated DEV capture yet.

"Before" is the console without the direction: no Beauty screen existed.

## Round 1 (fixed)

| Severity | Difference | Fix |
|---|---|---|
| major | Buttons of the design system filled the whole width (hero, date filter, operator row) | compact minimum size inside the Beauty theme |
| significant | Header and app bar kept the previous cream surface above the V2 page | the direction provides its own surface around header and pages |
| minor | Revenue card note was cut off on phones | shorter note |

## Analytics and Feature Flags (added with the analytics endpoint)

Analytics (`reference/analytics.png`, `round1/`, `final/`) reads `GET /control/analytics` of the Beauty service; clients
are counted, never identified. Round 1 found truncated card notes on phones (minor) and a singular "Отменена" card title
(minor); both fixed. The dashboard now has the weekly chart. Feature Flags (`final/flags-desktop-light.png`, V2 page
`flags`) lists what the platform feature-flags service returns; switches ask for confirmation and are enabled only for
operators with `ADMINS_MANAGE`. The capture's operator has no such permission, so they are disabled there.

## Kept deviations (final)

| Reference element | Reason |
|---|---|
| "Nearest time" column, popular services and categories | no agenda or per-service figures; analytics gives days and top salons |
| Weekday labels on the bars, average check and rating cards | bars carry day numbers (periods up to 30 days); `GET /control/analytics` has no rating, and counts, received money, clients and cancellations are shown instead |
| Moderation queue with approve/reject | no approval workflow in the API; suspend/restore with reason and review publication are the real controls |
| Appointment search by name or number, client name, "Create appointment" | no search parameter; operator registry carries no client identity; operators cannot book |
| Grouped status chips (new/active/done) | API filters by one status; all real statuses are offered |
| Branches, "Add branch" | no branch model in the schema |
| Global Specialists and Services pages | no `GET /control/specialists` or `/control/services`; both are tabs of the salon card |
| Catalog editing | categories are read-only in the API |
| Clients, Finance, Support and disputes, Notifications, Security | no Beauty endpoints (complaints need schema) |
| Sidebar order, white translucent active item, spaced "ZANGAR Control" header with date, bell button | shared console shell, not redrawn here; sidebar gradient moved to the V2 colours |
| Salon registry rating, export, city and rating filters; salon edit, portfolio, coordinates, commission | not in the API |
| Audit export, operator search | not in the API |
