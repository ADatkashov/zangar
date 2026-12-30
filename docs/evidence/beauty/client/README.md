# Client app: Beauty visual evidence

Captures come from `apps/zangar_client/test/beauty_shots_test.dart` (synthetic data, fake Beauty service,
400x800 logical) with the variables of `test/support/shot.dart`. Each image is a strip: the owner reference
first (where one exists), then the captures. `round1/` is before the fixes, `round2/` after.

References: `design/beauty/client/owner-2026-12-29/beauty-catalog.jpg` and `salon-booking.jpg`. No owner
reference exists for confirmation, visit, reschedule, cancel, payment, review, favourites, notices or invite;
they reuse the same cards, chips and buttons and were checked for consistency only.

## Round 1 discrepancies

| Screen | Severity | Discrepancy | Result |
|---|---|---|---|
| Catalog | significant | Back button not bordered, title not centred | Fixed (`ZPageHeader`) |
| Catalog | significant | Salon card was a small thumbnail row, reference is a wide photo | Fixed |
| Catalog | significant | Filter chips oversized, wrapped off screen | Fixed |
| Catalog | minor | Search field and category tiles bordered, reference uses tinted fills | Fixed |
| Reviews tab | minor | Header read "5,0 · 1" without the word | Fixed |
| All (200% text) | significant | Chips and service price overflowed at 360 dp | Fixed, covered by a test in ru/kk/en |

## Kept deviations

| Reference element | Reason |
|---|---|
| Verified check next to a salon name | No field in the Beauty API |
| District on salon cards and page | No field; address and distance are shown |
| Free time chips on catalog cards | No slot data in the list response; public slots do not exist |
| «Дома» filter chip | No at-home flag in the API |
| «Написать» button on the salon page | No client-to-salon chat |
| Tab bar under the catalog | The catalog is a pushed screen, like the other full-screen flows of the app |
| Sheet overlapping the gallery, compact left-aligned action pills | Minor, not done |
| Salon photos | The server has none in synthetic data: a neutral placeholder, never a stock picture |

Line icons for categories are Material icons, not the reference drawings. Sort «Топ-рейтинг» is the server's
default order and therefore starts selected.

## Round 3: server switch, public times, cancellation window (`round3/beauty-vs-v2.jpg`)

Reference renders of the V2 prototype beside `test/beauty_shots_test.dart` captures. Changes since round 2: primary
actions are the flat V2 indigo, guests see real free times, the confirmation states that the salon sees the client's
name and masked phone, and the appointment shows until when it can be moved or cancelled.

Still different from V2 (major unless noted): no free-time chips on salon cards (the list has no next-slot data per
salon), no district, distance or verified mark (not in the contract), no «Написать» (no salon chat), no booking
comment (no field), no «Дома» filter, salon photos absent in the fake data (minor, test data).

## Home Services against V2 and the follow-up references (`home-services/`)

`before-*.jpg` pairs each reference with the screen before this work, `after-v2.jpg` after it (two rounds: header and
actions first, then review chips and copy).

| Severity | Discrepancy | Result |
|---|---|---|
| major | Stack screens had a start-aligned title and a bare arrow instead of the centred title and tinted back button | fixed in `zangar_design` (`ZCheckoutHeader`, `ZPageHeader`, `ZBackButton`) for every screen that uses them |
| major | Primary actions were violet gradient stadiums, V2 uses flat indigo with a small radius | fixed (`ZHomeColors.primary`) |
| major | Review: title, prompt and criteria as a checkbox list | fixed: V2 copy and chips; only the three criteria the API stores |
| major | Service detail: no full-bleed gallery and sheet overlap; own header with title | open |
| major | Catalog: no «Нужно сегодня?» banner, popular-services photo grid or «Фикс. цена/Срочно/Рейтинг» chips | open: no urgency data; the grid and filters were not built |
| major | Order tracking: no map, ETA, distance or call button | open: no data source |
| major | Favourites, orders, order history: tab-style title and layout differ from the prototype | open: they follow the earlier owner references |
| minor | Home: extra second promo banner, no per-vertical price pill or photos | open |
| minor | Some gradient marks remain (order step dots) | open |

Not every Home Services screen was compared: profile, addresses, notifications, chat, payments, security and sign-in
have no V2 frame in the captured set and only received the shared header and button changes.

## Wave 2: remaining Home Services screens against V2 (`home-services/wave2/`)

Reference `reference-v2.jpg`; `before-*`, `round1-*`, `final-*` in light and dark. Captured by
`apps/zangar_client/test/design_shots_test.dart` (`ZANGAR_DARK=1` for dark; before this wave the dark run silently
rendered light for screens with a fixed theme mode, the `before-dark` sheet shows that).

| Screen | Discrepancy found | Severity | Result |
| --- | --- | --- | --- |
| Service details | boxed gallery under a title bar instead of a full-bleed photo with a sheet | major | fixed |
| Service details | category and "fixed price" chips, completed count, review previews above the fold | minor | kept: price type stays in the bottom bar, the rest has no field |
| Catalog | no "Popular services" grid | major | added from Home `popular`, below the categories |
| Catalog | category list repeats the category tiles (not in the reference) | minor | kept: it carries descriptions and ratings, and "All" on Home leads to it |
| Catalog | filter chips Fixed price / Urgent / Rating 4.8+, "Need it today?" banner, city chip | minor | not shown: the catalog API has no price-type or rating filter and no urgent availability |
| Profile | three quick tiles and one list instead of edit button and grouped lists | major | fixed |
| Profile | Settings group (language, theme, city, notifications) and Security inside the profile | minor | kept behind the gear (owner profile reference 2026-12-24) |
| Chat | full-width "Send" below the input instead of a square button beside it | major | fixed |
| Chat | contact card with online state | minor | not shown: threads have no presence field |
| Buttons, selected chips | old violet gradients | minor | fixed to V2 flat primary (sign-in, orders, favourites, catalog) |
| Favourites, orders, history, notifications, addresses, security | richer cards than the prototype (photos, ratings, timeline, grouping) | minor | kept: real data the prototype omits |
| Addresses | "Choose"/"Delete" buttons on the card | minor | kept in the card menu |
| Security | phone number row | minor | kept inside "Sign-in" |
| Payments, sign-in | not in the V2 prototype | - | only colour tokens changed |
