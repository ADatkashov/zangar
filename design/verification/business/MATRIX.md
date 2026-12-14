# ZANGAR Business pixel-perfect design audit matrix

Reference set of 68 JPEGs in `design/home-services/business/` ordered by timestamp and numeric suffix. Check the individual dimensions (65 at 800×1600, two at 1024×1536 and one at 1199×1312). Capture harness: `apps/zangar_business/test/support/shot.dart` + `test/design_capture_test.dart` (env-gated; 512x1024 dp logical canvas = 800x1600 px, same calibration as Pro), compare: `scripts/design_compare.py`.

Status legend: DESIGN_LOCAL_VERIFIED = headless harness compared against the JPEG (not device); DESIGN_IN_PROGRESS = rebuilt, remaining diffs listed; NOT_AUDITED = no design comparison yet (functional status in `docs/business/BUSINESS_IMPLEMENTATION_MATRIX.md` does NOT imply design match).

Shared chrome (all screens inherit): `lib/ui/biz_chrome.dart` (violet BizHeader with brand lockup, rounded-top white bottom nav with lavender pill, clover mark); nav icon set per reference. Accepted deviation: references mix a lavender pill (ref 11) and a plain filled icon (ref 33) for the selected tab; the pill variant is used.

| ref | original JPEG | screen | Flutter path | visual status | found diffs | fixes | evidence | accepted deviations |
|---|---|---|---|---|---|---|---|---|
| 01 | `WhatsApp Image 2026-12-12 at 11.19.30.jpeg` | Splash | `lib/shell/splash.dart` | DESIGN_LOCAL_VERIFIED | Z mark instead of clover, no waves, magenta oversize briefcase, dark gradient | clover painter, wave painter, violet briefcase, gradient sampled | ref01_splash_cmp.jpg | pager dots omitted (no real carousel); briefcase artwork recolored asset |
| 02 | `WhatsApp Image 2026-12-12 at 11.19.30 (1).jpeg` | Business sign-in | `` | NOT_AUDITED | - | - | - | - |
| 03 | `WhatsApp Image 2026-12-12 at 11.19.30 (2).jpeg` | Confirm number (SMS) | `` | NOT_AUDITED | - | - | - | - |
| 04 | `WhatsApp Image 2026-12-12 at 11.19.31.jpeg` | Representative registration | `` | NOT_AUDITED | - | - | - | - |
| 05 | `WhatsApp Image 2026-12-12 at 11.19.31 (1).jpeg` | Company registration | `` | NOT_AUDITED | - | - | - | - |
| 06 | `WhatsApp Image 2026-12-12 at 11.19.31 (2).jpeg` | Company information | `` | NOT_AUDITED | - | - | - | - |
| 07 | `WhatsApp Image 2026-12-12 at 11.19.31 (3).jpeg` | Data verification | `` | NOT_AUDITED | - | - | - | - |
| 08 | `WhatsApp Image 2026-12-12 at 11.19.31 (4).jpeg` | Application submitted | `` | NOT_AUDITED | - | - | - | - |
| 09 | `WhatsApp Image 2026-12-12 at 11.19.32.jpeg` | Application rejected | `` | NOT_AUDITED | - | - | - | - |
| 10 | `WhatsApp Image 2026-12-12 at 11.19.32 (1).jpeg` | Company connected | `` | NOT_AUDITED | - | - | - | - |
| 11 | `WhatsApp Image 2026-12-12 at 11.19.32 (2).jpeg` | Home A | `lib/ui/overview_screen.dart` | DESIGN_IN_PROGRESS | old Z mark, latest-orders title outside its card, generic nav | shared BizBrand lockup, latest-orders card with in-card header, new nav | ref11-16_cmp.jpg | promo banner art and quick-action tile gradient not pixel-matched; KPI values are real data |
| 12 | `WhatsApp Image 2026-12-12 at 11.19.32 (3).jpeg` | Home B | `` | NOT_AUDITED | - | - | - | - |
| 13 | `WhatsApp Image 2026-12-12 at 11.19.33.jpeg` | Home C | `` | NOT_AUDITED | - | - | - | - |
| 14 | `WhatsApp Image 2026-12-12 at 11.19.33 (1).jpeg` | Today summary | `lib/ui/today_screen.dart` | DESIGN_IN_PROGRESS | structure already matched; type sizes, icon sizes and tile shadows too small | hero count/title/icon enlarged, state tiles with shadow and 32dp icons, key metrics and attention rows enlarged | ref14_cmp.jpg (capture uses thin fixture: 1 order) | ref has no chart (numbers only), none added; yesterday delta pill only with yesterday orders; revenue is ledger value (em dash if unavailable); header date format abbreviated |
| 15 | `WhatsApp Image 2026-12-12 at 11.19.33 (2).jpeg` | Notifications | `` | NOT_AUDITED | - | - | - | - |
| 16 | `WhatsApp Image 2026-12-12 at 11.19.33 (3).jpeg` | Orders list | `lib/ui/queue_screen.dart` | DESIGN_IN_PROGRESS | plain AppBar, search+FilterChips, text cards | violet header with count pills, search toggle, cards with service glyph/number/address/slot/price/status/chevron | ref11-16_cmp.jpg | category prefix before service title absent (no field); inline Confirm/Decline/Assign actions kept under actionable cards (functional requirement, not in mock); filter icon omitted (no filter sheet) |
| 17 | `WhatsApp Image 2026-12-12 at 11.19.33 (4).jpeg` | New order incoming | `lib/ui/incoming_order_screen.dart` | DESIGN_IN_PROGRESS | plain AppBar | shared BizAppBar violet header | - | body not yet compared to JPEG |
| 18 | `WhatsApp Image 2026-12-12 at 11.19.33.jpeg` | Home (welcome variant) | `lib/ui/overview_screen.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 19 | `WhatsApp Image 2026-12-12 at 11.19.34 (1).jpeg` | Accept order confirmation sheet | `lib/ui/order_screen.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 20 | `WhatsApp Image 2026-12-12 at 11.19.34 (2).jpeg` | Order accepted (diptych) | `` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 21 | `WhatsApp Image 2026-12-12 at 11.19.34 (3).jpeg` | Assign master | `lib/ui/specialist_picker.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 22 | `WhatsApp Image 2026-12-12 at 11.19.34 (4).jpeg` | Replace master | `lib/ui/specialist_picker.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 23 | `WhatsApp Image 2026-12-12 at 11.19.34.jpeg` | Order detail in progress | `lib/ui/order_screen.dart` | DESIGN_IN_PROGRESS | sparkle brand, stepper connectors cut by gaps, title Заявка | BizBrand lockup, continuous stepper line, title Заказ №; | ref23_cmp.jpg | summary card layout (service category + service, price right, status chip), map button, message button, executor card with photo, client photos grid and bottom action bar are not yet matched |
| 24 | `WhatsApp Image 2026-12-12 at 11.19.35 (1).jpeg` | Order execution progress | `lib/ui/order_screen.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 25 | `WhatsApp Image 2026-12-12 at 11.19.35 (2).jpeg` | Estimate | `lib/ui/estimates_section.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 26 | `WhatsApp Image 2026-12-12 at 11.19.35 (3).jpeg` | Reschedule | `lib/ui/reschedule_sheet.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 27 | `WhatsApp Image 2026-12-12 at 11.19.35 (4).jpeg` | Photo report | `lib/ui/order_screen.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 28 | `WhatsApp Image 2026-12-12 at 11.19.35.jpeg` | Decline order | `lib/ui/decline_sheet.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 29 | `WhatsApp Image 2026-12-12 at 11.19.36 (1).jpeg` | Order history | `lib/ui/history_section.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 30 | `WhatsApp Image 2026-12-12 at 11.19.36 (2).jpeg` | Cancelled order | `lib/ui/order_screen.dart` | NOT_AUDITED | - | - | - | not yet compared (README name corrected to true sorted order) |
| 31 | `WhatsApp Image 2026-12-12 at 11.19.36 (3).jpeg` | Disputes list | `lib/ui/disputes_screen.dart` | DESIGN_IN_PROGRESS | plain AppBar | shared BizAppBar violet header | - | body not yet compared to JPEG |
| 32 | `WhatsApp Image 2026-12-12 at 11.19.36 (4).jpeg` | Dispute detail | `lib/ui/disputes_screen.dart` | DESIGN_IN_PROGRESS | plain AppBar | shared BizAppBar violet header | - | body not yet compared to JPEG |
| 33 | `WhatsApp Image 2026-12-12 at 11.19.36 (5).jpeg` | My services list | `lib/ui/services_screen.dart` | DESIGN_IN_PROGRESS | plain AppBar + ZCard list, text buttons, no search/filters, no thumbnails | violet header + search, filter chips with counts, cards with thumbnail/status pill/menu, pinned add button | ref33-38_cmp.jpg | `На модерации` chip and per-service order counts omitted (no backend field in list); thumbnail is a category tile when no cover |
| 34 | `WhatsApp Image 2026-12-12 at 11.19.37.jpeg` | Add service step 1 category | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 35 | `WhatsApp Image 2026-12-12 at 11.19.37 (1).jpeg` | Add service step 2 details | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 36 | `WhatsApp Image 2026-12-12 at 11.19.37 (2).jpeg` | Add service step 3 price | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 37 | `WhatsApp Image 2026-12-12 at 11.19.37 (3).jpeg` | Add service step 4 photos | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 38 | `WhatsApp Image 2026-12-12 at 11.19.37 (4).jpeg` | Add service step 5 review | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 39 | `WhatsApp Image 2026-12-12 at 11.19.38.jpeg` | Service published | `` | NOT_AUDITED | - | - | - | - |
| 40 | `WhatsApp Image 2026-12-12 at 11.19.38 (1).jpeg` | Service details | `` | NOT_AUDITED | - | - | - | - |
| 41 | `WhatsApp Image 2026-12-12 at 11.19.38 (2).jpeg` | Service statistics | `` | NOT_AUDITED | - | - | - | - |
| 42 | `WhatsApp Image 2026-12-12 at 11.19.38 (3).jpeg` | Edit service | `` | NOT_AUDITED | - | - | - | - |
| 43 | `WhatsApp Image 2026-12-12 at 11.19.39.jpeg` | Service status | `` | NOT_AUDITED | - | - | - | - |
| 44 | `WhatsApp Image 2026-12-12 at 11.19.39 (1).jpeg` | Deactivate service confirmation | `` | NOT_AUDITED | - | - | - | - |
| 45 | `WhatsApp Image 2026-12-12 at 11.19.39 (2).jpeg` | Categories list | `` | NOT_AUDITED | - | - | - | - |
| 46 | `WhatsApp Image 2026-12-12 at 11.19.39 (3).jpeg` | Services in category | `` | NOT_AUDITED | - | - | - | - |
| 47 | `WhatsApp Image 2026-12-12 at 11.19.39 (4).jpeg` | Team | `lib/ui/team_screen.dart` | DESIGN_IN_PROGRESS | plain AppBar + list cards + FAB, action icons | violet header with ... menu, search + add button row, filter pills with counts, employee cards (initials tile, specialty, rating from real stats, status, Pro link state, chevron) | ref47_cmp.jpg | no photos (no backend field, no fake people); shift flag means off shift, not busy; previous capture predates the label correction; ref sheet white container behind controls not reproduced |
| 48 | `WhatsApp Image 2026-12-12 at 11.19.40.jpeg` | Add employee | `` | NOT_AUDITED | - | - | - | - |
| 49 | `WhatsApp Image 2026-12-12 at 11.19.40 (1).jpeg` | Employee profile | `` | NOT_AUDITED | - | - | - | - |
| 50 | `WhatsApp Image 2026-12-12 at 11.19.40 (2).jpeg` | Edit employee | `` | NOT_AUDITED | - | - | - | - |
| 51 | `WhatsApp Image 2026-12-12 at 11.19.40 (3).jpeg` | Employee work schedule | `` | NOT_AUDITED | - | - | - | - |
| 52 | `WhatsApp Image 2026-12-12 at 11.19.40 (4).jpeg` | Team statistics | `` | NOT_AUDITED | - | - | - | - |
| 53 | `WhatsApp Image 2026-12-12 at 11.19.41.jpeg` | Employee busy calendar | `` | NOT_AUDITED | - | - | - | - |
| 54 | `WhatsApp Image 2026-12-12 at 11.19.41 (1).jpeg` | Employee orders | `` | NOT_AUDITED | - | - | - | - |
| 55 | `WhatsApp Image 2026-12-12 at 11.19.41 (2).jpeg` | Employee reviews | `` | NOT_AUDITED | - | - | - | - |
| 56 | `WhatsApp Image 2026-12-12 at 11.19.41 (3).jpeg` | Employee actions + deactivate sheet | `` | NOT_AUDITED | - | - | - | - |
| 57 | `WhatsApp Image 2026-12-12 at 11.19.41 (4).jpeg` | Consumer catalog Plumbing | `` | NOT_AUDITED | - | - | - | - |
| 58 | `WhatsApp Image 2026-12-12 at 11.19.43.jpeg` | Consumer catalog Climate | `` | NOT_AUDITED | - | - | - | - |
| 59 | `WhatsApp Image 2026-12-12 at 11.19.43 (1).jpeg` | Consumer catalog Furniture | `` | NOT_AUDITED | - | - | - | - |
| 60 | `WhatsApp Image 2026-12-12 at 11.19.44.jpeg` | Consumer catalog Electrical | `` | NOT_AUDITED | - | - | - | - |
| 61 | `WhatsApp Image 2026-12-12 at 11.19.44 (1).jpeg` | Consumer catalog Repair | `` | NOT_AUDITED | - | - | - | - |
| 62 | `WhatsApp Image 2026-12-12 at 11.19.45.jpeg` | Consumer catalog Cleaning | `` | NOT_AUDITED | - | - | - | - |
| 63 | `WhatsApp Image 2026-12-12 at 11.19.45 (1).jpeg` | Edit company | `lib/shell/company_edit_screen.dart` | NOT_AUDITED |  |  |  | edit form not yet compared |
| 64 | `WhatsApp Image 2026-12-12 at 11.19.45 (2).jpeg` | Company profile hub | `lib/shell/profile_screen.dart` | DESIGN_IN_PROGRESS | old sparkle brand, headings outside cards, small hero tile, small rows | shared BizHeader, headings inside cards, 88dp hero tile, larger rows with violet chevrons, status label Верифицирована | ref64_cmp.jpg (local capture) | E-mail row absent (no data field); schedule row is its own card, not inside address card; account/settings stack below hub kept (functional); hero overlap onto header not reproduced; bottom nav selected style differs (ref64 solid violet pill vs refs 11/47 lavender) |
| 65 | `WhatsApp Image 2026-12-12 at 11.19.45 (3).jpeg` | Employee week schedule grid | `lib/shell/company_edit_screen.dart` | NOT_AUDITED |  |  |  | week grid not yet compared |
| 66 | `WhatsApp Image 2026-12-12 at 11.19.46.jpeg` | Pro account linking | `` | NOT_AUDITED | - | - | - | - |
| 67 | `WhatsApp Image 2026-12-12 at 11.19.47.jpeg` | Activate employee confirmation | `` | NOT_AUDITED | - | - | - | - |
| 68 | `WhatsApp Image 2026-12-12 at 11.19.47 (1).jpeg` | Invite employee | `` | NOT_AUDITED | - | - | - | - |
