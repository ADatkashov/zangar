# ZANGAR Business pixel-perfect design audit matrix

Reference set of 68 JPEGs in `design/home-services/business/` ordered by timestamp and numeric suffix. Check the individual dimensions (65 at 800×1600, two at 1024×1536 and one at 1199×1312). Capture harness: `apps/zangar_business/test/support/shot.dart` + `test/design_capture_test.dart` (env-gated; 512x1024 dp logical canvas = 800x1600 px, same calibration as Pro), compare: `scripts/design_compare.py`.

Status legend: DESIGN_LOCAL_VERIFIED = headless harness compared against the JPEG (not device); DESIGN_IN_PROGRESS = rebuilt, remaining diffs listed; NOT_AUDITED = no design comparison yet (functional status in `docs/business/BUSINESS_IMPLEMENTATION_MATRIX.md` does NOT imply design match).

Shared chrome (all screens inherit): `lib/ui/biz_chrome.dart` (violet BizHeader with brand lockup, rounded-top white bottom nav with lavender pill, clover mark); nav icon set per reference. Accepted deviation: references mix a lavender pill (ref 11) and a plain filled icon (ref 33) for the selected tab; the pill variant is used.

## R7 — Company onboarding

Compared refs 04–10 with representative, company, profile, review, pending, rejected and active in both rounds. All seven onboarding images matched exactly, including legal form selection, consent and the rejection flow. Across 58 captures only the unrelated execution time changed. Existing differences in data, illustration and the enabled state of Continue remain.

## Screen comparisons

| ref | original JPEG | screen | Flutter path | visual status | found diffs | fixes | evidence | accepted deviations |
|---|---|---|---|---|---|---|---|---|
| 01 | `WhatsApp Image 2026-12-12 at 11.19.30.jpeg` | Splash | `lib/shell/splash.dart` | DESIGN_LOCAL_VERIFIED | Z mark instead of clover, no waves, magenta oversize briefcase, dark gradient | clover painter, wave painter, violet briefcase, gradient sampled | ref01_splash_cmp.jpg | pager dots omitted (no real carousel); briefcase artwork recolored asset |
| 02 | `WhatsApp Image 2026-12-12 at 11.19.30 (1).jpeg` | Business sign-in | `lib/ui/sign_in_screen.dart` | DESIGN_IN_PROGRESS | bare country dropdown + floating-label field; plain language text; arrow before label | white language pill (violet globe), boxed phone field (country selector + divider + national number) under an external label, arrow after «Продолжить»; frame logo now the violet clover + wordmark | ref02_after_cmp.jpg (local harness) | country selector shows «KZ +7» instead of the mock flag tile (kept for the existing sign-in test contract) |
| 03 | `WhatsApp Image 2026-12-12 at 11.19.30 (2).jpeg` | Confirm number (SMS) | `lib/ui/sign_in_screen.dart` | DESIGN_IN_PROGRESS | destination number ungrouped; resend shown as «· 60 s» | grouped destination («+7 700 123 45 67»), resend countdown as violet mm:ss («через 01:00»); 6 adaptive cells from the server challenge | ref03_after_cmp.jpg (local harness) | mock draws 4 boxes — visual mock only; server challenge length (6 on DEV) always wins per AGENTS.md OTP rule |
| 04 | `WhatsApp Image 2026-12-12 at 11.19.31.jpeg` | Representative registration | `lib/onboarding/onboarding_flow.dart` | DESIGN_IN_PROGRESS | floating labels only; policy links above the consent checkbox | external labels with required stars, mock hint texts, pill fields, terms/privacy paragraph under «Продолжить» (arrow at end) | ref04_after_cmp.jpg (local harness) | explicit consent checkbox above the button kept (legal mechanics, mock implies consent); «Выйти» secondary kept for account switching; position stays a text field (mock draws a dropdown look, no option list exists) |
| 05 | `WhatsApp Image 2026-12-12 at 11.19.31 (1).jpeg` | Company registration | `lib/onboarding/onboarding_flow.dart` | DESIGN_IN_PROGRESS | legal form was two ChoiceChips; floating labels | selectable ТОО/ИП cards (radio ring, icon, subtitle «Юридическое лицо»/«Индивидуальный предприниматель»), external labels with stars, BIN/sector hints | ref05_after_cmp.jpg (local harness) | catch during the wave: hint keys must be `<key>Hint` (a `<key>Hint` vs `hint_<key>` mismatch silently fell back to the offline text — fixed and debug-verified) |
| 06 | `WhatsApp Image 2026-12-12 at 11.19.31 (2).jpeg` | Company information | `lib/onboarding/onboarding_flow.dart` | DESIGN_IN_PROGRESS | logo was a text upload button; floating labels | tappable add-logo tile (camera + «Добавить логотип») beside the format hint pill, external labels with stars, mock hints incl. 0/300 counter, city/sector pill dropdowns with prefix icons | ref06_after_cmp.jpg (local harness) | address «my location» target icon omitted (no geolocation in onboarding — address is free text); dashed tile border is solid (no dashed-border helper) |
| 07 | `WhatsApp Image 2026-12-12 at 11.19.31 (3).jpeg` | Data verification | `lib/onboarding/onboarding_flow.dart` | DESIGN_IN_PROGRESS | plain two-column rows without icons/dividers | icon rows with dividers, sector as lilac pill, moderator info note under the card | ref07_after_cmp.jpg (local harness) | review keeps the official-name and representative rows the mock omits (verify-before-submit purpose) |
| 08 | `WhatsApp Image 2026-12-12 at 11.19.31 (4).jpeg` | Application submitted | `lib/onboarding/onboarding_flow.dart` | DESIGN_IN_PROGRESS | generic ListTile radios, no subtitles/note | vertical timeline (violet check / ringed current dot / hollow upcoming, connector line), submitted date as «08 дек 2026, 14:32», under-review subtitle, lilac info note | ref08_after_cmp.jpg (local harness) | - |
| 09 | `WhatsApp Image 2026-12-12 at 11.19.32.jpeg` | Application rejected | `lib/onboarding/onboarding_flow.dart` | DESIGN_IN_PROGRESS | reason as plain red text; corrections as plain list tiles | error-icon reason header, pink reason box, violet square-check correction rows | ref09_after_cmp.jpg (local harness) | «Выйти» secondary button kept below the fold (sign-out access) |
| 10 | `WhatsApp Image 2026-12-12 at 11.19.32 (1).jpeg` | Company connected | `lib/onboarding/onboarding_flow.dart` | DESIGN_IN_PROGRESS | two-column rows, no note | stacked summary (Компания → БИН → sector pill → Город) with icons, lilac info note, arrow-at-end «Перейти в кабинет» | ref10_after_cmp.jpg (local harness) | - |
| 11 | `WhatsApp Image 2026-12-12 at 11.19.32 (2).jpeg` | Home A | `lib/ui/overview_screen.dart` | DESIGN_IN_PROGRESS | old Z mark, latest-orders title outside its card, generic nav | shared BizBrand lockup, latest-orders card with in-card header, new nav | ref11-16_cmp.jpg | promo banner art and quick-action tile gradient not pixel-matched; KPI values are real data |
| 12 | `WhatsApp Image 2026-12-12 at 11.19.32 (3).jpeg` | Home B | `lib/ui/overview_screen.dart` | DESIGN_IN_PROGRESS | variant of ref 11 (completed-orders tile instead of revenue, different quick tiles/nav) | compared 2026-12-16: same overview screen, first-variant rule keeps ref 11 as governing; tile set follows ref 11 | ref12_after_cmp.jpg (local harness) | variant differences (4th KPI tile, quick actions «Календарь» vs «Аналитика», nav «Профиль» vs «Ещё») intentionally not built — one home screen, ref 11 governs |
| 13 | `WhatsApp Image 2026-12-12 at 11.19.33.jpeg` | Home C | `lib/ui/overview_screen.dart` | DESIGN_IN_PROGRESS | variant of ref 11 (same JPEG as ref 18) | governed by ref 11 per first-variant rule; overview capture compared 2026-12-16 | ref11_before_cmp.jpg (local harness) | variant only — no separate screen |
| 14 | `WhatsApp Image 2026-12-12 at 11.19.33 (1).jpeg` | Today summary | `lib/ui/today_screen.dart` | DESIGN_IN_PROGRESS | structure already matched; type sizes, icon sizes and tile shadows too small | hero count/title/icon enlarged, state tiles with shadow and 32dp icons, key metrics and attention rows enlarged | ref14_cmp.jpg (capture uses thin fixture: 1 order) | ref has no chart (numbers only), none added; yesterday delta pill only with yesterday orders; revenue is ledger value (em dash if unavailable); header date format abbreviated |
| 15 | `WhatsApp Image 2026-12-12 at 11.19.33 (2).jpeg` | Notifications | `lib/ui/notifications_screen.dart` (Business-local; shared view untouched for Pro) | DESIGN_IN_PROGRESS | plain material AppBar, undated white rows with bell icons and full dates, no filters/sections/tints/dots | violet BizHeader with mark-all-read icon and filter pills in the header bottom (BizAppBar bottom support), Сегодня/Вчера/дата sections, kind-tinted medallion cards with HH:mm times and unread dots, tap opens the related order | ref15_before_cmp.jpg (before) + ref15_cmp.jpg (after, local harness, 2 rounds) | order numbers in titles absent (no such field in NotificationFeed); Компания/Система tabs are honest empty states (feed carries booking events only — no company/payment/app-update source); section labels are plain (no lavender band behind them) |
| 16 | `WhatsApp Image 2026-12-12 at 11.19.33 (3).jpeg` | Orders list | `lib/ui/queue_screen.dart` | DESIGN_IN_PROGRESS | plain AppBar, search+FilterChips, text cards | violet header with count pills, search toggle, cards with service glyph/number/address/slot/price/status/chevron | ref11-16_cmp.jpg | category prefix before service title absent (no field); inline Confirm/Decline/Assign actions kept under actionable cards (functional requirement, not in mock); filter icon omitted (no filter sheet) |
| 17 | `WhatsApp Image 2026-12-12 at 11.19.33 (4).jpeg` | New order incoming | `lib/ui/incoming_order_screen.dart` | DESIGN_IN_PROGRESS | two cards, no countdown/customer/comment in the empty fixture, single start time, buttons outside the card | single ref card (orange bolt header, mm:ss deadline chip from the server deadline, № + grouped price, lavender-circle facts with map/call buttons, desired-time range from slotMinutes, customer comment bubble, actions inside the card); note box below kept | ref17_cmp.jpg (local harness) | category prefix absent (no category field on the partner order view); header bell/avatar chrome not reproduced on pushed screens; countdown computes at build (no periodic timer, queue pattern) |
| 18 | `WhatsApp Image 2026-12-12 at 11.19.33.jpeg` | Home (welcome variant) | `lib/ui/overview_screen.dart` | DESIGN_IN_PROGRESS | welcome variant of ref 11 (same JPEG as ref 13) | governed by ref 11 per first-variant rule; latest-orders rows show order number + service when the API provides them (harness fixture had none) | ref11_before_cmp.jpg (local harness) | variant only — no separate screen |
| 19 | `WhatsApp Image 2026-12-12 at 11.19.34 (1).jpeg` | Accept order confirmation sheet | `lib/ui/order_screen.dart` | DESIGN_IN_PROGRESS | confirm fired immediately with a generic dialog behind (error state visible) | ref-19 bottom sheet: violet check emblem, order number in body, lilac deadline (slot end) + cost tile, «Принять заказ»/«Отмена»; the screen button now opens the sheet before acting | ref19_after1_cmp.jpg (local harness) | sheet emblem slightly smaller than mock; incoming screen keeps its inline buttons |
| 20 | `WhatsApp Image 2026-12-12 at 11.19.34 (2).jpeg` | Order accepted (diptych) | `lib/ui/order_accepted_screen.dart` | DESIGN_IN_PROGRESS | confirm went straight back to the order screen with an assign button | post-confirm success screen: scalloped green seal with a white check + blue/yellow/violet confetti, order number in body, facts card (slot/address/masked customer + call-through), «Назначить исполнителя» (opens the picker) / «К заказу» | ref20_after2_cmp.jpg (local harness, left diptych panel resized to capture aspect) | diptych right panel is the same success screen without the card (export artifact); no share/export action added (no such API) |
| 21 | `WhatsApp Image 2026-12-12 at 11.19.34 (3).jpeg` | Assign master | `lib/ui/specialist_picker.dart` | DESIGN_IN_PROGRESS | bottom sheet over the order, left radios, linked-status subtitles only, no search/filters/stats/order card | full-screen rebuild: violet header + order card, name search, count filter pills, candidate cards (initials avatar, server rating/completed line, availability incl. busy-until from overlapping bookings, right radio, first free preselected), pinned assign/cancel | ref21_before_cmp.jpg (before) + ref21_cmp.jpg (after, local harness, 2 rounds) | no category line (no field); initials avatars (no photo field); title wraps to two lines at capture width |
| 22 | `WhatsApp Image 2026-12-12 at 11.19.34 (4).jpeg` | Replace master | `lib/ui/specialist_picker.dart` | DESIGN_IN_PROGRESS | same picker sheet as ref 21 | replace mode of the same screen: «Текущий мастер» card with Заменить action (selects first free), «Выберите нового мастера», Pro-notification plaque | implemented with ref 21 (same capture family) | same data limits as ref 21 |
| 23 | `WhatsApp Image 2026-12-12 at 11.19.34.jpeg` | Order detail in progress | `lib/ui/order_screen.dart` | DESIGN_IN_PROGRESS | sparkle brand, stepper connectors cut by gaps, title Заявка | BizBrand lockup, continuous stepper line, title Заказ №; | ref23_cmp.jpg | summary card layout (service category + service, price right, status chip), map button, message button, executor card with photo, client photos grid and bottom action bar are not yet matched |
| 24 | `WhatsApp Image 2026-12-12 at 11.19.35 (1).jpeg` | Order execution progress | `lib/ui/order_screen.dart` | DESIGN_IN_PROGRESS | header was «Заказ №…» for every status; no execution framing | header title «Выполнение заказа» + order-number subtitle for accepted/en-route/arrived/in-progress; stepper times from real events (already present) | ref24_after1_cmp.jpg (local harness) | category title, 5-node card stepper, work stages and specialist photo/rating/chat have no API data — shown from real fields only (specialist name/stats when returned) |
| 25 | `WhatsApp Image 2026-12-12 at 11.19.35 (2).jpeg` | Estimate | `lib/ui/estimate_detail_screen.dart` | DESIGN_IN_PROGRESS | estimate was only a read-only list row inside the order screen | full-screen rebuild: order card with approval pill, grouped Работы/Материалы lines with totals, Итого bar, approval stepper with created/decided times, status note, «Обновить статус» refresh and «История сметы» dialog from real events | ref25_cmp.jpg (local harness, 2 rounds) | «Изменить смету» omitted (no partner estimate-edit endpoint); no category line on the order card |
| 26 | `WhatsApp Image 2026-12-12 at 11.19.35 (3).jpeg` | Reschedule | `lib/ui/reschedule_screen.dart` | DESIGN_IN_PROGRESS | bottom sheet with day chips + slot chips and one button | full-screen rebuild: violet header + order card (labeled current slot), Новая дата row (system picker, 14-day horizon) and Новое время row (server slot grid, first available preselected), honest notification plaque, pinned actions | ref26_before_cmp.jpg (before) + ref26_cmp.jpg (after, local harness, 2 rounds) | reason cards «Причина переноса» now implemented (4 radio cards, default «По просьбе клиента»; reason required by `POST /partner/booking-requests/{id}/reschedule`, stored in `booking_event.reason_code`, V76); evidence ref26-reason-before.png / ref26-reason-after.png / ref26-reason-cmp.jpg (2 compare rounds, local harness); no category line «Сантехник» (order has no category field); plaque drops the mock's customer-confirmation clause (partner reschedule moves the slot immediately); submit label stays «Перенести заказ» (truthful) vs mock «Отправить запрос…»; no category line |
| 27 | `WhatsApp Image 2026-12-12 at 11.19.35 (4).jpeg` | Photo report | `lib/ui/order_history_screen.dart` (OrderPhotosScreen) | DESIGN_IN_PROGRESS | shared EvidencePhotos chip list inside the order screen | full screen: header + order card (completed pill «Работы выполнены»), До/После segmented tabs scrolling to grouped grids with zoom badges and fresh per-tap URLs, uploaded-by-specialist note, report-history dialog from real events; inline strip in the order screen (ref 24) with «ещё» into this screen | ref27_after1_cmp.jpg + ref24_after2_cmp.jpg (local harness) | specialist comment row omitted (no such partner field); harness thumbs show the broken-image fallback because the fake photoViewUrl throws |
| 28 | `WhatsApp Image 2026-12-12 at 11.19.35.jpeg` | Decline order | `lib/ui/decline_screen.dart` | DESIGN_IN_PROGRESS | centered AlertDialog over the order screen, left radios, dialog labels («Специалисты загружены»…), optional 240-char comment, dialog actions Назад/Отклонить | full-screen rebuild to the JPEG (2026-12-15): violet header «Отказ от заказа» + order-number subtitle, order card (service, grouped price, «Новый» pill, slot range, address), five reason cards with right radios (first preselected, selected highlighted), comment field mandatory for «Другая причина» with 200-char counter and inline error, customer-notification plaque, pinned «Отклонить заказ»/«Отмена» actions; reason labels now match the mock wording | ref23_before_cmp.jpg (before) + ref23_cmp.jpg (after, local harness, 3 rounds) | category line absent (PartnerBookingView has no category field — the service title leads the card and wraps to two lines at capture width); status pill uses the short «Новый» label; header overflow «⋯» absent (shared BizAppBar chrome); counter renders «0/200» (Material default) vs mock «0 / 200»; the mock's «Климентарий» typo is spelled correctly. NOTE: the task brief named `11.19.35 (1).jpeg` for this screen — that file is actually «Выполнение заказа» (ref 24); the decline PNG above is the one implemented |
| 29 | `WhatsApp Image 2026-12-12 at 11.19.36 (1).jpeg` | Order history | `lib/ui/order_history_screen.dart` | DESIGN_IN_PROGRESS | history was a dated list inside the order screen, no timeline/narrow rows | full-screen rebuild: violet header + order card, vertical chronology (lifecycle titles, actor subtitles, today/yesterday times, green final node) and Фотоотчёт/Смета/Изменения/Комментарии navigation rows into real screens/dialogs | ref29_cmp.jpg (local harness, 2 rounds) | subtitle sentences absent (event details/subjects are not exposed to partners, B4); no category line |
| 30 | `WhatsApp Image 2026-12-12 at 11.19.36 (2).jpeg` | Cancelled order | `lib/ui/order_screen.dart` | DESIGN_IN_PROGRESS | reason/initiator were two fact rows inside the main card; generic header | header «Отменённый заказ» + subtitle; dedicated card: structured reason category, initiator role, cancellation time from the server timeline when present; chronology via the history screen (ref 29) | ref30_after1_cmp.jpg (local harness) | no category line on the order card; inline timeline lives on the history screen, not the cancelled screen |
| 31 | `WhatsApp Image 2026-12-12 at 11.19.36 (3).jpeg` | Disputes list | `lib/ui/disputes_screen.dart` | DESIGN_IN_PROGRESS | no search, FilterChips without counts, plain text cards, long status labels | violet header with subtitle, search pill (client-side over the fetched list), count-badge chips (counts from one unfiltered read; list stays server-filtered), status medallion + pill + «Сегодня/Вчера» date cards; BizAppBar height grows when a subtitle is present | ref31_cmp.jpg (local harness) | no DSP number or customer name (no such fields on the partner dispute view — the service title leads the card instead), chip labels are the real backend statuses (Открыт/Решён/Отклонён/Отменён) not the mock's «На рассмотрении», search hint omits «клиенту» (no field to search) |
| 32 | `WhatsApp Image 2026-12-12 at 11.19.36 (4).jpeg` | Dispute detail | `lib/ui/dispute_detail_screen.dart` | DESIGN_IN_PROGRESS | dispute opened as a section inside the order feedback block | full screen: header card with status banner, Детали/Переписка/Файлы/Решение tabs with count badges, essence card (reason, initiator role, date), evidence thumbs, party positions from real thread messages, composer with photo attach while open, frozen composer + resolution when decided (W6 client over API 1.62.0) | ref32_cmp.jpg (local harness) | title uses the order number (no DSP-number field in the partner contract); customer name and service category absent (no such fields); evidence thumb shows the broken-image fallback under the fake harness URL |
| 33 | `WhatsApp Image 2026-12-12 at 11.19.36 (5).jpeg` | My services list | `lib/ui/services_screen.dart` | DESIGN_IN_PROGRESS | plain AppBar + ZCard list, text buttons, no search/filters, no thumbnails | violet header + search, filter chips with counts, cards with thumbnail/status pill/menu, pinned add button | ref33-38_cmp.jpg | `На модерации` chip and per-service order counts omitted (no backend field in list); thumbnail is a category tile when no cover |
| 34 | `WhatsApp Image 2026-12-12 at 11.19.37.jpeg` | Add service step 1 category | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 35 | `WhatsApp Image 2026-12-12 at 11.19.37 (1).jpeg` | Add service step 2 details | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 36 | `WhatsApp Image 2026-12-12 at 11.19.37 (2).jpeg` | Add service step 3 price | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 37 | `WhatsApp Image 2026-12-12 at 11.19.37 (3).jpeg` | Add service step 4 photos | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 38 | `WhatsApp Image 2026-12-12 at 11.19.37 (4).jpeg` | Add service step 5 review | `lib/ui/service_wizard.dart` | DESIGN_IN_PROGRESS | single scrolling form (not five steps) | real five-step wizard: category, details, price, photos (local pick, upload after publish), review with edit shortcuts; stepper in header | ref33-38_cmp.jpg | service type / on-site toggle / extra options / fixed-vs-range price / description counter 250 omitted (no backend fields); price is `priceFrom`; photos upload after create |
| 39 | `WhatsApp Image 2026-12-12 at 11.19.38.jpeg` | Service published | `lib/ui/services_screen.dart` (ServicePublishedScreen) | DESIGN_IN_PROGRESS | small green circle check, generic subtitle, text-only card, Done/Edit buttons | painted violet check-badge with rays, named success subtitle, cover/category/duration/price card, «Просмотреть услугу»/«Добавить ещё услугу»/«Вернуться в мои услуги» actions | ref39_cmp.jpg (local harness) | cover falls back to a category tile without a gallery image; price has no «от» (no priceType in the partner model) |
| 40 | `WhatsApp Image 2026-12-12 at 11.19.38 (1).jpeg` | Service details | `lib/ui/service_details_screen.dart` | DESIGN_IN_PROGRESS | no details screen existed (card tap went straight to the edit form) | new read-only details: hero card (cover, published pill, title, category, price), gallery row with add tile, description/duration rows with edit pencils, published banner, Edit/Deactivate actions (shared confirmation sheet) | ref40_cmp.jpg (local harness) | «Тип услуги» row omitted (no backend field); gallery thumbs are real endpoint rows (empty fixture = add tile only); initials/tile cover without a gallery image |
| 41 | `WhatsApp Image 2026-12-12 at 11.19.38 (2).jpeg` | Service statistics | `lib/ui/services_screen.dart` stats block in the edit form | DESIGN_IN_PROGRESS | ref-41 analytics page (views/transitions/revenue/chart) has no API | order-count statistics from `GET /partner/services/{id}/stats` shown in the service edit form (captured 2026-12-15) | service_stats_card.png (local harness) | views, order transitions, revenue, daily chart and last-orders list are not exposed by any endpoint — not invented |
| 42 | `WhatsApp Image 2026-12-12 at 11.19.38 (3).jpeg` | Edit service | `lib/ui/services_screen.dart` (ServiceEditScreen) | DESIGN_IN_PROGRESS | photos below the form, stacked fields in wizard order, «N мин» duration labels, generic save label | restructured: photos section first, title → category (layers prefix icon) → description → side-by-side cost + duration dropdown with «до 1 часа» labels, master/included/work-hours below, «Сохранить изменения» bar | ref42_cmp.jpg (local harness) | photos section internals (tile grid, «Главное» badge) differ — shared with wizard step 4 and no cover flag exists server-side; «Тип услуги» omitted (no backend field) |
| 43 | `WhatsApp Image 2026-12-12 at 11.19.39.jpeg` | Service status | `lib/ui/service_status_screen.dart` | DESIGN_IN_PROGRESS | status was only a badge + toggle button on details/form | dedicated screen from service details: cover card with published/hidden pill, activity switch (shared deactivate sheet), period row «Всегда активна», 30-day tiles, note, temporary-deactivate button | ref43_after1_cmp.jpg (local harness) | views/transitions tiles are «—» (no analytics API); period row has no chevron (no scheduling contract); delete button omitted (no delete endpoint) |
| 44 | `WhatsApp Image 2026-12-12 at 11.19.39 (1).jpeg` | Deactivate service confirmation | `lib/ui/services_screen.dart` (_DeactivateServiceSheet) | DESIGN_IN_PROGRESS | sheet already existed from an earlier wave (red pause emblem) | emblem recoloured to the mock's orange-on-peach pause; sheet verified over the status screen | ref44_after_cmp.jpg (local harness) | sheet keeps the service-title subtitle line the mock omits |
| 45 | `WhatsApp Image 2026-12-12 at 11.19.39 (2).jpeg` | Categories list | `lib/ui/service_categories_screen.dart` | DESIGN_IN_PROGRESS | (baseline capture compared) | layout/search/counts already match the mock; no code change in this wave | ref45_cmp.jpg (local harness) | category icons are generic tiles (no icon field in the contract; the mock's faucet/bolt/broom glyphs are not inventable per category) |
| 46 | `WhatsApp Image 2026-12-12 at 11.19.39 (3).jpeg` | Services in category | `lib/ui/service_categories_screen.dart` (CategoryServicesScreen) | DESIGN_IN_PROGRESS | full-width add button; rows were title+pill+«от» price+minutes | header card with add-service pill at right; photo-thumb rows (cover/icon), plain price, «до 1 часа» duration, Активна/Неактивна pills, … edit affordance | ref46_after_cmp.jpg (local harness) | category icon is generic (no per-category icon in the contract); covers are icon tiles when the fake has no imageUrl |
| 47 | `WhatsApp Image 2026-12-12 at 11.19.39 (4).jpeg` | Team | `lib/ui/team_screen.dart` | DESIGN_IN_PROGRESS | plain AppBar + list cards + FAB, action icons | violet header with ... menu, search + add button row, filter pills with counts, employee cards (initials tile, specialty, rating from real stats, status, Pro link state, chevron) | ref47_cmp.jpg | no photos (no backend field, no fake people); shift flag means off shift, not busy; previous capture predates the label correction; ref sheet white container behind controls not reproduced |
| 48 | `WhatsApp Image 2026-12-12 at 11.19.40.jpeg` | Add employee | `lib/ui/specialist_form.dart` (SpecialistFormScreen) | DESIGN_IN_PROGRESS | bottom sheet with floating-label fields, no cards/header | full-screen rebuild: violet header, «Основная информация» card (ФИО* with example hint, phone, specialty, experience), Pro-connection toggle card wired to the real add-vs-invite paths, pinned submit | ref48_before_cmp.jpg (before) + ref48_cmp.jpg (after, local harness, 2 rounds) | photo block omitted (no photo API); role tiles omitted (single Мастер role in MVP); specialty is a text field (no catalog API); no country selector on the phone field |
| 49 | `WhatsApp Image 2026-12-12 at 11.19.40 (1).jpeg` | Employee profile | `lib/ui/employee_screen.dart` | DESIGN_IN_PROGRESS | phone duplicated in identity card + chip, specialty duplicated, list-style stats card, no schedule subtitle, lavender shift badge | phone only in the in-card contact chip, specialty only in identity, experience only as row subtitle; separate nav cards; 3-tile statistics (completed/rating/on-time —); «График работы» card with effective-schedule subtitle; mint activity pill (off-shift honestly reads «Не на смене») | ref49_cmp.jpg (local harness) | initials avatar (no photo field); on-time tile is an em dash (no server definition, B11); Pro-link explanation card and orders/reviews/activity buttons below the fold are functional additions not in the mock |
| 50 | `WhatsApp Image 2026-12-12 at 11.19.40 (2).jpeg` | Edit employee profile | `lib/ui/specialist_form.dart` (SpecialistFormScreen from the profile) | DESIGN_IN_PROGRESS | bottom sheet with floating-label fields | full-screen rebuild: identity header card (initials, specialty, mint pill), «Основная информация» card, effective-schedule row into the real schedule editor, Pro-link status card, shift/employment switches, «Сохранить изменения» | ref50_cmp.jpg (local harness, 2 rounds) | no photo/camera badge and no employment-type/schedule-mode dropdowns (no backend fields); phone stays editable (mock shows a lock) |
| 51 | `WhatsApp Image 2026-12-12 at 11.19.40 (3).jpeg` | Employee work schedule | `lib/ui/specialist_schedule_screen.dart` | DESIGN_IN_PROGRESS | hint text + per-day Switch cards, short day names, plain time buttons, generic save label | ref-51 rebuild: identity card (initials, specialty, mint pill, calendar button -> ref-53 busy calendar), Недельный график/Исключения segmented bar (exceptions pane is an honest unavailable note — no date-exception backend, B10), one card with violet checkboxes + full weekday names + time pills, lavender info banner, full-width «Сохранить график» | ref51_cmp.jpg (local harness) | initials avatar (no photo field); Sunday off-pill narrower than the mock's full-width bar |
| 65 | `WhatsApp Image 2026-12-12 at 11.19.45 (3).jpeg` | Employee week schedule grid | `lib/ui/employee_activity_screen.dart` (week mode) | DESIGN_IN_PROGRESS | mock shows a 7-column time grid; implemented week mode is the ref-53 single-day timeline | same server data (orders + slotMinutes snapshot + effective window) drives the ref-53 day timeline; the grid is an alternative presentation of ref 65 | ref65_cmp.jpg (shows the delta vs the day-timeline capture) | first-variant rule: ref 53's day timeline is the canonical «Неделя» mode; the 7-column grid variant is recorded, not implemented (would need a fourth mode the mocks never label) |
| 52 | `WhatsApp Image 2026-12-12 at 11.19.40 (4).jpeg` | Team statistics | `lib/ui/team_stats_screen.dart` | DESIGN_IN_PROGRESS | per-specialist text list | period pills, 4 KPI tiles, painted bar chart with highlight bubble, employee performance list, painted load donut on GET /partner/team-stats | ref52_cmp.jpg | no employee photos or green presence dots (no data), no Все сотрудники link, no info icon on load card, chart axis scale rounded to 5 |
| 53 | `WhatsApp Image 2026-12-12 at 11.19.41.jpeg` | Employee activity calendar | `lib/ui/employee_activity_screen.dart` | DESIGN_IN_PROGRESS | month-only grid, no week timeline, no slotMinutes in the partner order model | week default (identity+schedule card, week strip with working dots, time-proportional day timeline from slotMinutes, free gaps >=15m, summary tiles orders/free/load, honest em dash without window/duration), month kept with its keys, list mode; next-month tooltip bug fixed (nextPeriod) | ref53_cmp.jpg (local harness capture) | no break block (no backend break field; hour renders free), initials avatar (no photo API), ref weekday name for 16 Dec 2026 is wrong vs the real calendar; summary tiles below the fold at capture height |
| 54 | `WhatsApp Image 2026-12-12 at 11.19.41 (1).jpeg` | Employee orders | `lib/ui/employee_orders_screen.dart` (EmployeeOrdersScreen) | DESIGN_IN_PROGRESS | identity card, counted chips and priced cards already existed from an earlier wave | captured 2026-12-15: name/specialty/active pill, orders count + rating from stats, Все/Активные/Завершённые/Отменённые chips with counts, cards with number + price | employee_orders.png (local harness) | service photo thumbnails have no data source (icon tile kept) |
| 55 | `WhatsApp Image 2026-12-12 at 11.19.41 (2).jpeg` | Employee reviews | `lib/ui/employee_reviews_screen.dart` | DESIGN_IN_PROGRESS | custom sparkle header (off-brand mark), lavender status badge, datetime instead of date-only | shared BizAppBar header, mint activity pill, date-only review dates («18 дек 2026»); identity/breakdown/service-filter structure already matched and kept | ref55_before_cmp.jpg (before) + ref55_cmp.jpg (after, local harness, 2 rounds) | no laurel wreath decoration; no «С фото» pill and no review photos (partner review contract carries neither); cards lead with the service (no customer identity in contract) |
| 56 | `WhatsApp Image 2026-12-12 at 11.19.41 (3).jpeg` | Employee actions / deactivate | `lib/ui/employee_screen.dart` | DESIGN_IN_PROGRESS | deactivate was a plain AlertDialog | ref-56 bottom sheet: red person-off emblem, named consequence body, lilac bullet note (history preserved, active orders first, reactivation possible), red «Деактивировать» + «Отмена» | activate_dialog.png harness twin (same sheet component, activate side) | specialist photo/rating pill on the profile header have no data source |
| 57 | `WhatsApp Image 2026-12-12 at 11.19.41 (4).jpeg` | Consumer catalog Plumbing | `` | NOT_AUDITED | - | - | - | - |
| 58 | `WhatsApp Image 2026-12-12 at 11.19.43.jpeg` | Consumer catalog Climate | `` | NOT_AUDITED | - | - | - | - |
| 59 | `WhatsApp Image 2026-12-12 at 11.19.43 (1).jpeg` | Consumer catalog Furniture | `` | NOT_AUDITED | - | - | - | - |
| 60 | `WhatsApp Image 2026-12-12 at 11.19.44.jpeg` | Consumer catalog Electrical | `` | NOT_AUDITED | - | - | - | - |
| 61 | `WhatsApp Image 2026-12-12 at 11.19.44 (1).jpeg` | Consumer catalog Repair | `` | NOT_AUDITED | - | - | - | - |
| 62 | `WhatsApp Image 2026-12-12 at 11.19.45.jpeg` | Consumer catalog Cleaning | `` | NOT_AUDITED | - | - | - | - |
| 63 | `WhatsApp Image 2026-12-12 at 11.19.45 (1).jpeg` | Edit company | `lib/shell/company_edit_screen.dart` | DESIGN_IN_PROGRESS | floating-label fields only, no header/legal sections | ref-63 rebuild: header card (logo tile + camera badge, trade name, «Верифицирована» pill for ACTIVE), external labels with required stars, live counters, phone prefix icon, read-only legal card (legal name + lock), Control note, «Сохранить изменения» | ref63_after1_cmp.jpg (local harness) | email and BIN are not in the partner-profile contract (WhatsApp field kept instead); description counter uses the real 300 limit, not the mock's 200; logo tile is not an upload affordance on this screen |
| 64 | `WhatsApp Image 2026-12-12 at 11.19.45 (2).jpeg` | Company profile hub | `lib/shell/profile_screen.dart` | DESIGN_IN_PROGRESS | old sparkle brand, headings outside cards, small hero tile, small rows | shared BizHeader, headings inside cards, 88dp hero tile, larger rows with violet chevrons, status label Верифицирована | ref64_cmp.jpg (local capture) | E-mail row absent (no data field); schedule row is its own card, not inside address card; account/settings stack below hub kept (functional); hero overlap onto header not reproduced; bottom nav selected style differs (ref64 solid violet pill vs refs 11/47 lavender) |
| 66 | `WhatsApp Image 2026-12-12 at 11.19.46.jpeg` | Pro account linking | `lib/ui/pro_link_screen.dart` | DESIGN_IN_PROGRESS | linking was a static card inside the employee profile | dedicated screen opened from that card: identity header with connected pill, account rows (phone/status/company binding), numbered how-it-works note, «Обновить статус» re-reading the specialists list | ref66_after_cmp.jpg (local harness) | portrait is initials (no photo field); binding value reads «Эта компания» (company trade name is not in the specialist contract) |
| 67 | `WhatsApp Image 2026-12-12 at 11.19.47.jpeg` | Activate employee confirmation | `lib/ui/employee_screen.dart` | DESIGN_IN_PROGRESS | plain AlertDialog («Назад»/«Активировать сотрудника» text buttons) | ref-67 bottom sheet: green emblem, named body with working-hours/Pro clause, lilac bullets (catalog appearance, schedule-based orders), violet «Активировать сотрудника» + «Отмена», close X | ref67_after1_cmp.jpg (local harness) | profile header photo/rating/reviews-count have no data source |
| 68 | `WhatsApp Image 2026-12-12 at 11.19.47 (1).jpeg` | Invite employee | `lib/ui/specialist_form.dart` (SpecialistFormScreen invite mode) | DESIGN_IN_PROGRESS | invite form rebuilt in the employee wave (#441) | captured 2026-12-15 against ref 68: ФИО/телефон/специализация/опыт fields, Pro-connection toggle card, «Отправить приглашение» | invite.png (local harness); ref68 compare pending device capture | minor spacing/token differences only at this scale |

## R7 — Business order details

Checked order details, acceptance, execution, photo report and cancellation against the comparison sheets for refs 19, 24, 27 and 30. In both rounds, 57 of 58 images matched exactly. Only the execution slot advanced from 15:47 to 15:51. Fixture image placeholders remain. No production map or device verification inferred.

## R7 Business order presentation

Both rounds matched 57 of 58 baseline captures byte for byte. Only the moving execution time changed from 15:41–17:41 to 15:44–17:44. Compared refs 16 and 17 with queue and incoming order in each round. Existing fixture counts, actions and navigation differences remain.

## R7 — Employee details

Reviewed refs 49, 50, 54, 56 and 67 against details, editing, employee orders and both confirmation sheets. Both standard runs matched 57 of 58 PNGs, with only the live execution time differing. An additional temporary employee deactivation fixture also matched twice. Initials and sparse test orders remain as before.

## R7 service catalog and team

Reviewed publication confirmation, detail and status cards, add/edit specialist
fields, availability and initials against refs 39, 40, 43, 48 and 50 twice.
The existing fixture uses letter avatars, placeholder service covers and
server-backed fields. Both 58-capture runs matched all 57 static fixtures
byte for byte. The unrelated execution card moved from 15:44 to 15:04 with
the fixture clock. No golden baselines changed.

## R7 — Order navigation

Reviewed refs 15 and 17 with notifications, queue and decision captures. Both rounds matched 57 of 58 images byte for byte. Only the execution time moved from 15:47 to 15:48 and 15:49. Existing differences in item counts and incoming actions are unchanged.

## R7 — Service wizard

Compared refs 34–38 twice. Wizard fixtures start empty unlike the populated examples. All five matched baseline exactly in both runs. Only execution clock differed across 58 captures.

## Employee activity

Compared ref 53 to week and month captures twice after extracting daily workload and sharing the schedule formatter. Same pixels as the corresponding baselines. Fixture bookings and dates differ from the reference.

## Order detail (README #18, file `11.19.34.jpeg`; «23» above) — 2026-12-21 production-plan pass

Evidence: `ref18_order_detail_round2_after.png` (capture, accepted order, 512x1024 dp harness, not device) and
`ref18_order_detail_round2_cmp.jpg` (reference | capture | overlay). Before capture was compared the same session (price missing because the harness fixture used `FIXED`; real API sends `fixed`).

| Discrepancy | Severity | Result |
|---|---|---|
| Current stepper step drew a violet play icon on a violet disc (invisible) | major | fixed: white disc + violet play, as in the reference |
| Summary card: price and status pill stacked at right, round service icon, dividers between fact rows, «кв.» prefix | major | fixed (round 1) |
| Comment box tint was beige-grey | minor | fixed: lavender |
| Bottom bar: outlined secondary + filled primary side by side | major | done: «Перенести» + «Заменить мастера»; «Отменить заказ» stays below (reference has no cancel; the function is required) |
| Reference «Завершить заказ» | blocker-by-rule | not built: Business completion authority undecided (D6, `BLOCKERS.md`) |
| Category title «Сантехник» above the service, status pill colour (orange) | minor | no category field in the partner view; pill uses the shared status kind colour |
| Map button on the address row, chat buttons, executor photo/rating/chevron, client photos block | significant | no API: no messaging, no executor photo; rating shows real stats (— when none); photos block appears only when real photos exist |
| Header: status-bar area and white fade at the bottom of the gradient; step times under labels | minor | times show when the timeline has events (empty in the fixture); gradient fade not done |

## Orders list (README #16, `11.19.33 (3).jpeg`) — 2026-12-21 production-plan pass

Evidence: `ref16_orders_list_round1_cmp.jpg` (before the fix, rich fixture), `ref16_orders_list_round2_cmp.jpg` + `ref16_orders_list_round2_after.png` (local harness, not device). The old capture fixture had no order numbers/prices, which hid that the card already follows the reference; a new `capture orders list` fixture carries real fields.

| Discrepancy | Severity | Result |
|---|---|---|
| Slot shown as «21 дек, 14:20» instead of «Сегодня/Вчера, HH:mm» | major | fixed (`formatDayTime`) |
| Chevron under the status pill | minor | fixed: separate right-edge chevron |
| Status pill colours/icons (ref: green «В работе», orange «Ожидает», no icon) | minor | kept: shared `ZStatusKind` mapping used by all Business screens; changing it is a cross-screen design-system decision |
| Category prefix «Сантехник · …», per-category icons | minor | no category field in the partner order view |
| Header: back arrow, title under logo left-aligned, filter icon instead of refresh, fade | minor | refresh kept (real function); no filter sheet exists |
| Filter chips «Новые/В работе/Ожидают/Завершены» vs real «Новые/Активные/Завершённые» | minor | chips follow real server groupings and counts |
| Inline Подтвердить/Отклонить/Назначить on actionable cards | n/a | kept: functional requirement, not in the mock |

## New order incoming (README #17, `11.19.33 (4).jpeg`) — 2026-12-21 production-plan pass

Evidence: `ref17_incoming_round1_cmp.jpg` (before), `ref17_incoming_round2_cmp.jpg` + `ref17_incoming_round2_after.png` (local harness, not device).

| Discrepancy | Severity | Result |
|---|---|---|
| «№ HS-…» with a space | minor | fixed: «№HS-…» (test expectation updated) |
| Address without «кв.» | minor | fixed |
| Comment plate tint | minor | fixed (lavender) |
| Category prefix, peach header tint, larger deadline chip, notification dot + avatar, bottom nav, dividers between facts | minor | not built: no category field; chrome belongs to the pushed-screen pattern; chip size/dividers left (cosmetic) |

## Order flow screens 19, 23, 24, 25 — 2026-12-21 production-plan pass (local harness, one compare round each + shared fixes)

Evidence: `ref19_accept_sheet_round1_cmp.jpg`, `ref23_decline_round1_cmp.jpg` (README #23 = `11.19.35.jpeg`), `ref24_execution_round1_cmp.jpg`, `ref25_estimate_round1_cmp.jpg` (reference | capture | overlay). Second rounds only for what changed in code; the rest stay DESIGN_IN_PROGRESS.

| Discrepancy | Screens | Result |
|---|---|---|
| Address without «кв.» | 19-25 family | fixed everywhere via shared `orderAddress()` |
| «Создан» step showed a play icon for new orders (ref: check) | 19, 23 | fixed in `OrderHeader` |
| Price beside title instead of right-aligned, category title | 23, 25 | not changed / no category field |
| 5-node card stepper, «Этапы работ», «Комментарий мастера», executor photo/chat | 24 | not built: no work-stage, master-comment or photo data in the partner contract (honest absence) |
| «Изменить смету» button | 25 | not built: estimates are authored by Pro; Business has no edit endpoint |
| Accept sheet is shorter with a smaller emblem | 19 | cosmetic, kept |
| Screens 20 (diptych graphic, different aspect), 21/22, 26, 27, 29-32 | — | not re-compared this pass; see their earlier rows; compared captures exist in the scratch run but were not reviewed |

## Ref 11 — Home dashboard variant A (2026-12-22, 2 compare rounds)
Evidence: `ref11_home_round0_cmp.jpg` (before), `ref11_home_round2_cmp.jpg` + `ref11_home_round2_after.png` (after; fixture with order numbers via `test/design_capture_orders_test.dart`).
Fixed: KPI tiles — single-line labels (scale-down), larger values, equal tile heights (major); recent-orders row — `№HS-…` / service / day-time on separate lines, «Сегодня/Вчера» labels, no truncation (major).
Kept deviations (recorded): bottom bar tabs Команда/Профиль vs reference Специалисты/Ещё (shared shell, variants B/C differ; first-variant rule overridden by existing 5-tab IA); «Активна» chip and bell unread dot are not rendered — no company-status / unread-count field on this screen's API (honest absence); status pill keeps a leading icon (shared `ZStatusBadge`); promo uses trophy icon instead of crown illustration (asset not in design system).

## Ref 14 — Today summary (2026-12-22, 2 compare rounds)
Evidence: `ref14_today_round1_cmp.jpg` (poor fixture without numbers), `ref14_today_round2_cmp.jpg` (rich fixture via `design_capture_orders_test.dart`).
Result: composition, KPI tiles, key indicators and «Требуют внимания» rows (№ / service / reason) match; no code change needed. Minor, kept: «% к вчера» chip has no arrow glyph; tile shadow slightly heavier; the «Просрочен на N мин» red reason depends on `decisionDeadline` being present.

## Ref 15 — Notifications (2026-12-22, 2 compare rounds)
Evidence: `ref15_notifications_round0_cmp.jpg` (before), `ref15_notifications_round1_cmp.jpg` (after, `orderNumber` from API 1.72.0 now shown as «№HS-… · service»).
Kept deviations (recorded): the reference duplicates the back arrow (internally inconsistent header) — one arrow kept; reference rows for payments, company approval, new specialist and app update have no source in `/partner/notifications` (booking events only) — honest absence, no fabricated rows; reference puts the number in the title/second line text («Услуга: Сантехник · …», «Клиент подтвердил выполнение») — the feed has no such body text, so the subtitle carries `№ · service`; unread red dot and «Заказы» tab dot are rendered from real `read`/unread flags.

## Section C — Services 33–46 (2026-12-22, round 1 compare for all, round 2 where code changed)
Evidence: `design/verification/business/ref{33..46}_*_cmp.jpg` (reference | capture | overlay).
Fixed: 35/36 section heading size; 37 first-photo badge «Главное» (was «1»); 38 review rows as bordered cards, bold label / regular value (round 2 `ref38_review_round2_cmp.jpg`); 45 + 46 per-category icons (shared `serviceCategoryIcon`), bolder names (round 2 files).
Kept deviations / honest absences (API 1.x has no source): 33 «На модерации» chip and per-service order counts; 35/36/38/40/42 «Тип услуги» (home/office), «Требуется выезд», fixed-vs-range price, paid add-on options; 39 3D success illustration and full-bleed header (asset not in design system); 41 dedicated statistics screen with views/clicks/revenue/time-series (backend has only order counts by status — statistics card kept inside the edit screen; views/clicks shown as «—» on ref 43); 43 «Удалить услугу» (no DELETE `/partner/services/{id}`); 42 labels-above field style (cross-cutting: Material outlined floating-label fields kept); fixtures carry no photos, so thumbnail rows are compared structurally only.
Backend backlog added to BLOCKERS: service analytics (views, order transitions, revenue, daily series), service delete/archive, service type + visit fee + add-on options, moderation state.

## Section D — Team 47–56, 68 (2026-12-22; 65–67 not yet compared — capture 65 reuses the schedule screen, 66/67 pending)
Evidence: `design/verification/business/ref{47..56,65..68}_team_round1_cmp.jpg`; round 2 for changed screens: `ref53_team_round2_summary.png`, `ref54_team_round2_tabs.png`.
Fixed: 53 summary tiles scale down instead of ellipsis («3 ч 30 мин»); 54 order-filter chips scroll horizontally (4th chip was clipped, unreachable), selected chip solid primary without check; 56 added employee deactivate capture (`test/team_capture_test.dart`), sheet matches reference (red accent, bullets).
Matches closely: 47, 51, 52, 55 (structure/typography/colors).
Kept deviations / honest absences: employee photos (no photo field; initials avatar) on 47/49/50/51/53/54/55; «Занят» status and rating on team rows (no busy state; rating shown only with data); 48 role picker (Мастер/Бригадир/Менеджер), «Тип занятости», +7 country selector, and photo upload — no API fields; Pro toggle is administrator-bound by security rule; 49/56 profile is single scrolling screen with action rows rather than tabs «Информация/График/Заказы/Действия» (open design item); 50 phone editable (API allows) vs locked field in reference; 54 order number/price appear only when present in data; 55 «С фото», review photos and reviewer name absent from API; 68 invite is a toggle inside the add form (phone required), not a dedicated screen with intro banner/SMS note (open design item).

### Section D addendum — 66, 67 compared (2026-12-22); 65 still pending
66 Pro link status: structure, rows, numbered how-to steps and button match (`ref66_team_round1_cmp.jpg`); deviations: no photo, «Привязка к компании» shows «Эта компания» (company name not in the specialist payload), no chevron on identity card.
67 Activate sheet: green accent, bullets, buttons match (`ref67_team_round1_cmp.jpg`); minor: Cancel label purple vs dark in reference, icon glyph differs (Material vs custom). Profile behind the sheet is the single scrolling screen (see open design item for 49/56).
65 (week grid schedule): not compared yet — needs its own capture.

## Section E — Company 63–64 (2026-12-22, round 1)
Evidence: `ref63_company_round1_cmp.jpg`, `ref64_company_round1_cmp.jpg`.
63 edit company: header block, verified chip, labelled fields, locked legal block with lock icons, info note and save button match structurally. Deviations: ours has real extra fields (city, address, WhatsApp; 300-char description) and no e-mail field (not in company contract); legal block sits below the fold because of the extra fields; field style = shared floating-label outlined (see section C note).
64 company hub: hero card, section cards (main info, contacts, address/schedule) match. Deviations: no e-mail row (no field); ours adds Город and «Рабочий график» as separate rows and real extras (company account, reviews, disputes); «Безопасность»/«Поддержка» rows live elsewhere in the app (not on hub); sphere label truncates («Сфера деятельнос…»).
No code change this round; status stays DESIGN_IN_PROGRESS.

## Section F — Auth/onboarding 01–10 (2026-12-22): 02, 03, 04 compared; 01 and 05–10 captures generated, review pending
Evidence: `ref02_auth_round0_cmp.jpg` → `ref02_auth_round1_cmp.jpg`; `ref03_auth_round1_cmp.jpg`; `ref04_auth_round1_cmp.jpg`, `ref04_auth_round2_legal.png`; `ref01_auth_round1_cmp.jpg` (not yet reviewed).
Fixed: onboarding frame logo 64→84, title spacing 25→36, art 230 with top gap (02 vertical rhythm now matches reference); back arrow primary-colored (03/04); legal footer on 04 now two centered lines with compact links instead of broken wrapping.
Kept deviations: clover mark drawn as quartered circle, 3D illustrations (storefront/phone) vs reference flat/other art (assets not in design system); 03 OTP is 6 cells (server challenge length, security rule) vs 4 in mock; 04 mandatory terms checkbox (business rule) and no role dropdown arrow; Continue appears muted while the form is invalid (reference is always active); illustration sits under the buttons, not pinned to the screen bottom.

### Section F addendum — refs 01, 05–10 compared (round 1, 2026-12-22)
Evidence: `ref01_auth_round1_cmp.jpg`, `ref05..10_auth_round1_cmp.jpg`.
Result: composition, block order, field set and buttons match; the frame polish from 02–04 (logo size, spacing, back arrow) applies to all of them. Status stays DESIGN_IN_PROGRESS pending a round-2 recapture of 05–10 and a DEV check.
Kept deviations / honest absences:
- 05: BIN field shows a live 0/12 counter and a smaller business-form card (reference has taller cards, no counter).
- 06: logo upload hint text differs from the mock; description has a 0/300 counter below the field; city is an unselected dropdown until chosen (mock shows Алматы prefilled).
- 07: the review also lists the official name, first name and last name (real API fields); the reference omits them.
- 08: timeline rows are looser than the reference; the submitted timestamp comes from the real application.
- 09: the reference subtitle «К сожалению…» is absent (the reason card carries the server text); no back arrow because Back is swallowed on this terminal state; extra «Выйти» button (session control).
- 10: the card matches the reference; the illustration is 3D vs the flat reference.
- All: clover mark is a quartered circle and illustrations are repo assets, not the owner's artwork; the 6-digit OTP rule overrides the 4-box mock on 03.

### Section F round 2 — 05–10 (2026-12-22)
Evidence: `ref05..10_auth_round2_cmp.jpg`.
Fixed: `OnboardingFrame.compact` (steps after representative registration: logo 56, header gap 16) so the company/profile/review/status screens match the reference's smaller mark and tighter header; the Continue button on 05 moved from y≈1322 to y≈1250 of 1600 (reference 1177 — remaining gap is the taller field/card spacing, kept as minor). Deviations from round 1 unchanged.
Status: 01–10 DESIGN_IN_PROGRESS until DEV capture.

### Section D — ref 65 reviewed against the reference image (2026-12-22)
Reference: employee schedule = profile card (photo, role, «Активен», rating) + Неделя/Месяц tabs + week navigation + 7-day time grid (09:00–19:00) with assigned-order blocks + legend + «Настроить график».
Current app has no per-employee week time-grid: the closest screens are `SpecialistScheduleScreen` (personal working hours editor, shown for ref 51) and the activity calendar/day summary (`activity_calendar.dart`, `employee_activity_screen.dart`).
Verdict: MAJOR gap, not a quick fix — needs a new week-grid widget fed by the existing bookings API filtered by specialist (data exists via orders with specialist + start/end; no new endpoint identified yet, to be confirmed). Employee photo and rating are absent from the API (honest absence). Status stays NOT_STARTED for the grid; tracked as open design item OD-65.

## Section A re-compare — refs 21, 26, 27, 29–32 (2026-12-22)
Evidence: `ref{21,26,27,29,31,32}_orders_round1_cmp.jpg`, `ref30_orders_round1_cmp.jpg` → `ref30_orders_round2_cmp.jpg`. Ref 20 is a diptych export (the compare script cannot split it): to be compared by hand later.
- 21 Assign master: composition, order card, search, filter chips, list, buttons all match. Kept: initials avatars (no employee photos in API), real counts, plumbing icon vs the faucet pictogram.
- 26 Reschedule: slot pickers + info note + CTA match; reason list absent because the reschedule contract takes only the slot (documented in `reschedule_screen.dart`); CTA label «Перенести заказ», info note shorter than the mock («и должен подтвердить изменение» is not true for the business-initiated flow).
- 27 Photo report: tabs + grouped sections match; photo thumbnails are placeholders in the harness (no network); mock's «Комментарий мастера» and «История фотоотчёта» rows absent (no API field / no screen).
- 29 Order history: timeline and link rows match; actor labels show the role (Клиент/Компания/Мастер) instead of the mock's narrative text; photo/estimate/changes counters limited to real data; «Изменения и переносы» row absent.
- 30 Cancelled order: FIXED — the 4-step lifecycle stepper no longer shows in the header of cancelled/declined orders (`order_header.dart`); round 2 shows a title-only header like the reference. Remaining: reason/initiator card sits below the order card instead of above the timeline; cancel time absent from API; harness history is empty.
- 31 Disputes list: structure and tabs match; row titles are the service/topic (dispute number and client name are not in the API), tab set shows real statuses (Открыт/Решён/Отклонён), search placeholder shortened accordingly, no bottom bar in the harness.
- 32 Dispute detail: header, status banner, tabs, essence, evidence and party positions match; evidence thumbnails/video and «+N» tile absent (placeholders only), no «Добавить комментарий» button (comments are on the Переписка tab), heading shows the order number because the dispute number is not in the API.
Status: unchanged (DESIGN_IN_PROGRESS) pending DEV capture.

### Section A — ref 20 Order accepted, compared by hand (2026-12-22)
The reference is a two-panel export (full screen + header-only variant); the full-screen left panel is compared side by side with the capture (aspect differs, so no overlay): `ref20_accepted_round1_cmp.png`, `ref20_accepted_round2_cmp.png`.
Fixed: the violet header gradient now fades out behind the heading (end at 30% of the screen instead of 50%), so the muted subtitle is legible on a near-white ground as in the reference (background at subtitle height went from rgb 180,151,254 to 252,248,255).
Kept deviations: confetti drawn smaller/closer to the badge, icon is a plumbing glyph vs the faucet pictogram, the card shows the real service title where the mock shows a category line, CTA/secondary labels are tighter («К заказу»; the mock's typo «К зазазу» is not copied). Status unchanged pending DEV capture.

### Section A round 2 — refs 19, 23, 24, 25 (2026-12-22)
Evidence: `ref19_confirm_round2_cmp.jpg`, `ref23_decline_round2_cmp.jpg`, `ref24_execution_round2_cmp.jpg`, `ref25_estimate_round2_cmp.jpg` (ref | capture | overlay).
- Ref 19 (confirm sheet): fixed in round 2 — badge 96→120 / inner 72→88, check icon 40→48, title 26 px, body 18 px, larger gap under the badge; sheet is now taller like the reference. Kept: no status-bar/map button in the dimmed background (harness), real service title instead of the category line.
- Ref 23 (decline): matches in structure (reasons, comment field, info note, CTAs). Kept deviations: header is taller than the reference and the real service title replaces the category line; the comment field has no bordered frame and the counter sits below it.
- Ref 24 (execution): kept deviations — no «Этапы работ» sub-stage block and no «Фото с места работ» / «Комментарий мастера» (API has no work-stage, photo-report or master-comment data), stepper shows the 4 real lifecycle stages, executor shows initials and «★ — (0 заказов)» because rating/photo are absent in the API.
- Ref 25 (estimate): kept deviations — no «Изменить смету» button (estimate editing endpoint absent), summary card shows the service title and the schedule rather than category/subtitle, tall empty header band.
Status unchanged (DESIGN_IN_PROGRESS) pending DEV capture.

### Refs 24 and 25 — work stages, master comment, estimate edit (2026-12-22, branch `agent/refs2425`, backend `V65__order_stages`)
Process: reference JPEGs opened; «before» = `ref24_stages_before.png` / `ref25_edit_before.png` (same harness, no report contract); 2 compare rounds on the harness canvas 400x800dp @2x (`scripts/design_compare.py`).
Round 1 discrepancies (stages card, before fixes): no vertical connector between nodes (significant); active node was a thick filled ring instead of thin ring + inner dot (significant); pending titles muted although the reference uses the normal text colour (minor). Fixed in round 2: connector line through IntrinsicHeight rows, ring+dot node, normal title colour, «2 из 4» count kept. Block order now follows ref 24 (executor, stages, photos, master comment; chronology and estimate follow below).
Evidence: `ref24_stages_before.png`, `ref24_stages_after.png`, `ref24_stages_round2_cmp.jpg` (ref | capture | overlay), `ref24_photo_comment_after.png`, dark: `ref24_stages_dark.png`, `ref24_photo_comment_dark.png`; ref 25: `ref25_edit_button_round2_cmp.jpg` («Изменить смету» outlined pencil button under «Обновить статус»), edit form `ref25_edit_form.png`, dark + KK `ref25_edit_form_dark_kk.png`.
- Ref 24 «Этапы работ»: now real data (`GET /partner/booking-requests/{id}/work-report`, stages added/advanced by Pro or by the company). Card hidden when there are no stages and the order is not being executed (no invented stages). «Готово»/«Начать» and «Добавить этап» are extra functional controls not drawn in the mock.
- Ref 24 «Фото с места работ»: unchanged inline strip from the existing photo endpoints (`booking_photo`, kinds before/after/evidence; produced by the Pro app); the Business app cannot upload photos (no partner upload endpoint) — follow-up for Pro/Business owner decision.
- Ref 24 «Комментарий мастера»: real (`order_work_note`), editable by the company while the order is executed, read-only afterwards, hidden when empty and not editable.
- Ref 25 «Изменить смету»: real (`PUT /partner/booking-requests/{id}/estimates/{estimateId}`), only for an open (proposed) estimate while the order is arrived/in progress; the edit form itself has no owner reference (built on the ref-25 composition tokens; recorded as a no-reference screen).
- Kept deviations: executor card still initials and «★ — (0 заказов)» (no rating/photo in the API); 5-node card stepper of ref 24 not changed here; the screen shows edit controls to every partner role (the app has no role signal) — the server answers 403 `insufficient_role` for VIEWER and the UI shows «Недостаточно прав»; harness thumbnails are placeholders.
Status unchanged (DESIGN_IN_PROGRESS) pending DEV capture.

### Section F — ref 01 splash round 2/3 (2026-12-22)
Evidence: `ref01_splash_round2_cmp.jpg` (before), `ref01_splash_round3_cmp.jpg` (after).
Fixed: wordmark 60→66 px (width now matches the reference), tagline 22→25 px with wider box, dots moved down (extra gap under the tagline).
Kept deviations: repo briefcase artwork is a front-facing glass briefcase on a round base, the reference is a three-quarter view on an oval plinth (owner artwork not in repo); clover mark drawn natively; background waves are approximations; no status bar/home indicator (harness). Status unchanged pending DEV capture.

### Section D — ref 65 employee week time-grid (OD-65 closed for the grid, 2026-12-22)
Evidence: `ref65_week_round1_cmp.jpg` (before: day-chip strip + day list only), `ref65_week_round2_cmp.jpg` (after).
Implemented: new `ActivityWeekGrid` (`lib/ui/employee_week_grid.dart`) — 7 day columns × hour axis (09:00–19:00, extended to cover any booking), real bookings of the specialist drawn as blocks (slot .. slot + `slotMinutes`, 1 h when the snapshot is absent), tappable header selects the day (keys `activity-week-day-YYYY-MM-DD` reused, non-working days tinted), legend «Назначенный заказ / Свободное время» (RU/KK/EN). The old chip strip is replaced by the grid header; the day detail list stays below. Test: `employee_week_grid_test.dart` (column placement, height ∝ duration).
Kept deviations: screen title «Календарь занятости» + refresh (ref «График сотрудника» + ⋯), identity card shows initials/work window instead of photo + rating (absent from API), no «Настроить график» CTA on this screen (schedule editing lives in the specialist-schedule screen), no «Месяц» pill alignment (adds «Список»), block text wraps tighter, the grid is taller (52 px/h) so the legend sits below the fold at 800×1600.
Status unchanged (DESIGN_IN_PROGRESS) pending DEV capture.

### Section D — refs 49, 56, 68 decisions (2026-12-22)
- Ref 49 (employee profile) re-compared: composition matches (identity card, phone/Pro pills, info/specializations/statistics/schedule rows, Edit + Deactivate CTAs; `ref49_employee_profile_round2_cmp.jpg`). Kept: initials instead of photo, «126 отзывов» shown as «(126)», «98% выполнено в срок» shown as «—» (no on-time metric in API), extra «Аккаунт ZANGAR Pro» status card (real link state).
- Ref 56 shows the same profile as four tabs «Информация / График / Заказы / Действия» + action rows. Decision (first variant wins, ref 49 precedes): the single scrolling profile of ref 49 stays; the actions of ref 56 exist as buttons (edit, schedule, orders, reviews, activity, deactivate with confirm sheet). Recorded as a kept deviation; the open design item for tabs is closed.
- Ref 68 (invite): the dedicated invite route now carries the intro banner «Добавьте сотрудника в команду…» and the SMS note above «Отправить приглашение»; title «Пригласить сотрудника» (RU/KK/EN strings). Evidence `ref68_invite_round1_cmp.jpg` → `ref68_invite_round2_cmp.jpg`. Kept: field order/labels differ (name first, no country flag/contact picker, specialty and experience are text fields — no specialization catalog or «Тип занятости» in API), no work-schedule row on the invite form, Pro-connection toggle retained (invite on/off).
Status unchanged (DESIGN_IN_PROGRESS) pending DEV capture.

## Section C — Services lifecycle UI wired to the real API (2026-12-22, branch agent/services-ui)
Backend contract (openapi `archive`/`restore`/`addons`/`analytics`, `archived`, `serviceType`, `visitFee`, `moderationState`) is consumed by `lib/services/services_api.dart` + `service_lifecycle.dart`.
Evidence (2 rounds, local harness `test/design_capture_services_test.dart`, light+dark `svc_*_after.png`, compares `ref33_svc_lifecycle_round2_cmp.jpg`, `ref35_svc_type_round2_cmp.jpg`, `ref36_svc_extras_round2_cmp.jpg`, `ref41_svc_stats_round2_cmp.jpg`, `ref43_svc_status_round2_cmp.jpg`). Round 1 found: chart axis glyphs without theme font, type row stacked under its label; round 2 fixed both (type row inline when width allows).
- 33: filter chips Все/Активные/Неактивные/На модерации/Архив computed from `moderationState`/`archived`; moderation/rejected/archived pills; menu Архивировать / Восстановить. Kept absence: per-service order counts.
- 35/36/38/40/42: «Тип услуги» (дома/офис/везде), «Выезд мастера» + fee (`visitFee`), paid add-ons (max 10, written via `PUT addons`), shown in review, details, edit. Kept absences: «Требуется выезд» switch, fixed-vs-range price, add-on checkbox rows (list with remove used).
- 41: new `ServiceStatsScreen` from `analytics`: views/orders/completed/revenue, daily views chart, 7/30/90 filter. Kept absences: «Сегодня»/custom range, «Переходы в заказ», previous-period deltas, recent-orders list.
- 43: tiles use real 30-day views/orders («Переходы» stays «—»); «Удалить услугу» is soft archive with confirmation, archived shows Восстановить (returns paused) and a disabled switch; 409 `service_archived` handled on all edit/activate paths.
### Section A — ref 28 Complete order (D6, 2026-12-22)
Evidence: `ref28_complete_round1_cmp.png` (before the tweaks), `ref28_complete_round2_cmp.png` (ref | capture | overlay), `ref28_complete_dark.png` (dark theme). Harness: `test/complete_order_capture_test.dart`.
Implemented: full-screen route `CompleteOrderScreen` (not a dialog) reached from the order screen button `action-complete`, shown only for an order in progress and only when `GET /partner/access` lists `BOOKINGS_COMPLETE` (OWNER, MANAGER). Order card, «Подтверждение выполнения» checklist (real photo count from `/photos`, final price = approved estimates or the order price), mandatory reason field, attestation checkbox, info note, «Завершить заказ» (enabled after the checkbox, reason required) and «Отмена»; unsaved-changes guard; RU/KK/EN; light and dark. Backend: `POST /api/v1/partner/booking-requests/{id}/complete`, audit event action `complete`, role `business`, reason as detail.
Round 2 fixes: section headings 22→18 px (matched the reference width), audit note moved under the reason field.
Kept deviations: no status bar / back arrow / «⋯» in the harness header; the card shows the real service title and the real status «В работе» (the reference pill «Работы выполнены» and category line are not data we have); rows have no chevrons (no photo-report / estimate sub-screens are wired from here, no dead controls); the «Результат работ» row is the mandatory reason input instead of a static quality text with a green tick (no quality data exists); orders are completable only from `in_progress` (server state machine). Status unchanged (DESIGN_IN_PROGRESS) pending DEV capture.

### Lead review 2026-12-22 — refs 33 and 43 (viewed side by side)
Opened `ref33_svc_lifecycle_round2_cmp.jpg` and `ref43_svc_status_round2_cmp.jpg`. Composition, chip row (fifth «Архив» chip scrolls off the 800 px canvas), card anatomy, status pills, tiles, info plaque and the two bottom buttons follow the references. Kept deviations: no per-service order count on cards (list API has none), no cover photos in fixtures, no back arrow / «⋯» in the capture harness, «Переходы» tile stays «—» (no source), «Удалить услугу» is «Архивировать услугу» by owner decision (soft delete). Status unchanged (DESIGN_IN_PROGRESS).

### DEV capture 2026-12-23 (main 80d04b8, APK run 51279506356, capture run 51285221922)
Real DEV sign-in through `dev-app-login-capture.yml` (role=business, `verify_business`) succeeded; Orders list captured with live DEV data (21 orders, counters All 21 / Active 1 / Completed 17): `design/verification/business/dev/dev_orders_list_run51285221922.png`. The run then failed: the Business today-summary step timed out and the emulator died (`adb: device not found`, ColorBuffer errors), so no other screen was captured. First attempt (run 51283436099) failed earlier with «Request failed» on the phone step (DEV backend unreachable at that moment). Per the one-retry rule no further dispatch was made. No screen status raised; Orders list DEV-vs-reference comparison still owed. Not PRODUCTION_READY.
## Honest visual re-verification (2026-12-23)

Method: full capture suite (`design_capture_test`, orders, services, work_report; 75 captures, headless harness, 800x1600 canvas) compared against the owner JPEGs with `scripts/design_compare.py` (3-panel: reference | capture | blend); every compare image was opened. Round 1 = unmodified main (51a8593); round 2 = after the fixes listed below. No status was raised; statuses in the table above are unchanged. Compare images kept for the fixed screens: `reverify-2026-12-23-ref{02,08,18,30}-round*.jpg`; the rest were reviewed in a scratch directory and are described below. Severity: blocker / major / minor.

Fixes made (shared code, minimal):
- **Brand mark (refs 02-10, major)**: the onboarding clover rendered as a circle split by a cross (radii of 1000 were rescaled by Flutter into quarter-discs). Now four rounded petals (`onboarding_frame.dart`). Round 2 on ref 02 confirms petals.
- **Onboarding header (refs 05-10, major)**: compact variant was nearly as tall as the sign-in header (CTA ~40 px lower than the mock). Mark 42/70, wordmark 26/32, pill padding tightened; ref 08 CTA now ~30 px from the mock (was ~60 px).
- **Pushed-screen header (refs 18, 21, 27, 29, 30, 32, 36 etc., major)**: back arrow and actions sat in the title row under the brand row; the mock puts back + brand + actions on one row and only the title below. `BizHeader` now renders back and trailing actions in the brand row for titled headers. Round 2 refs 18 and 30 show back arrow on the brand row. Harness note: screens captured as the navigator root (21, 27, 29, 31, 47, 52) have no back arrow by construction.
- `team_operations_test` tap on `employee-schedule` made robust with `ensureVisible` (header geometry shifted the button to the viewport edge).

Per-screen verdicts (round 2 where re-captured; "data" = honest absence already recorded above):
| ref | verdict | remaining differences |
|---|---|---|
| 01 splash | minor | plinth/podium under briefcase missing, briefcase asset differs, wave shapes simplified, status bar absent (harness) |
| 02 sign-in | minor (logo fixed) | disabled-state Continue is dark gray vs saturated violet (empty phone), illustration is a different storefront asset, headline ~15 px higher, language pill is higher |
| 03 OTP | minor | 6 cells (rule), illustration differs, spacing ~10 px tighter |
| 04 representative | minor | Должность is a text field not a dropdown (recorded), consent checkbox kept, header mark taller than mock |
| 05 company | minor | cards slightly taller, BIN counter 0/12 extra, illustration cut by viewport (scroll) |
| 06 profile | major (known) | city dropdown has no default, extra fields push WhatsApp below the fold, logo tile border solid; no address locate icon |
| 07 review | minor | extra rows (official name, first/last name) recorded earlier |
| 08 pending | minor | header ~30 px taller, illustration asset differs, button fills slightly flatter |
| 09 rejected | minor | extra «Выйти» button, reason text single line, illustration asset differs |
| 10 active | minor | row typography lighter, illustration asset differs |
| 16 orders list | major (accepted) | header lacks back/filter icons and larger wordmark row; cards carry inline Confirm/Decline/Assign actions (functional) and a status vocabulary different from the mock; count pills real not mock numbers |
| 17 incoming | minor | header has bell only (no avatar, no unread dot), no bottom nav in harness, category prefix absent (data) |
| 18 order detail | major (data) | header fixed; still no category title, no executor photo/rating/chat, no client photos grid, price block simplified, bottom bar is Reschedule/Replace/Cancel vs mock Edit/Complete; stepper has no timestamps |
| 21 assign master | minor | initials instead of photos (data), counts from 2 real masters; header shape matches after round 2 |
| 22 replace master | not separately captured | same capture family as 21 |
| 27 photo report | major (harness) | photo tiles show broken-image fallback (fake URL); «Фото загружены мастером» note, master comment and history rows below the fold; first group header «До работ» not «Поe работ» typo in mock |
| 29 history | minor | no per-event subtitle sentences (data), «Изменения и переносы» row absent, photo count 2 vs 8 (fixture) |
| 30 cancelled | major | mock stacks reason/initiator/cancel time as first card and shows the chronology on the same screen; ours shows address/time card, executor block and an «История пуста» link; header fixed. Chronology inline is not built (B4/B8 data) |
| 31 disputes | minor | no DSP numbers/customer (data), search hint shorter, status vocabulary differs; header now matches |
| 32 dispute detail | major (data) | no category, DSP number, evidence video/count, party names; evidence thumb is broken-image fallback in harness |
| 36 add service step 3 | major (data) | one «Цена от» option instead of fixed/range cards, extras are one checkbox without prices/add-option dialogs (no backend fields) |
| 41 service stats | major (data) | capture shows a 4-tile order/revenue grid with a monthly chart under a category title and 7/30/90 pills; mock is service-titled with Today/7/30/custom, deltas, last orders list. Views/conversion not exposed by any endpoint (see ref 41 row above) |
| 47 team | major (data) | no photos (initials), no rating/stars in rows, counts reflect the real fixture; nav icons differ (Orders/Services glyphs) |
| 48 add employee | major | mock has role cards (Мастер/Бригадир/Менеджер), photo picker, country-code phone, specialization dropdown and an active Pro toggle; ours has name, phone, text specialization, experience and a disabled Pro toggle. Role/photo/employment type have no backend fields; spec dropdown could be built from the services catalog (follow-up) |
| 49 employee profile | minor | initials not photo, 98 % on-time shown as «—» (no data), extra Pro-account card |
| 50 edit employee | major | mock has phone locked with lock icon, specialization dropdown, employment type, inline schedule selector; ours has schedule link, experience, «На смене» switch, no employment type (no field) |
| 51 weekly schedule | minor | matches in structure and values; initials avatar, header lacks the rating chip |
| 52 team statistics | minor | week order starts Чт in the fixture, no photos/availability dots, donut slightly different; structure matches |
| 53 activity calendar | major | mock is a week strip with a day timeline (free-slot chips, break, 3 summary tiles); ours is a week grid (the ref 65 layout), so ref 53 day-list view is not implemented |
| 54 employee orders | major (data) | no order thumbnails, no prices and status dots; fixture shows one order; header brand glyph rendered as a different mark during load (flagged, not fixed) |
| 55 employee reviews | minor | no photos in reviews, no «С фото» filter (no field); rating breakdown matches |
| 63 edit company | major | mock edits name/description/phone/email with legal data card; ours also edits city/address/WhatsApp and has no e-mail field, legal block below the fold; counters 15/120 vs 61/200 are fixture values |
| 64 company hub | minor | sections differ (city/work-schedule separated, extra account/reviews/disputes rows), nav is the shared one |
| 65 employee week grid | minor | structure equals ref; ours labelled «Календарь занятости», current week 14-20 vs 8-14 (fixture date), no rating chip, no «Настроить график» in the captured viewport |
| 66 Pro link | minor | initials not photo, copy slightly shorter, phone differs (fixture) |
| 67 activate dialog | minor | sheet matches; backdrop shows the profile page not the actions tab, emblem is a check variant, name differs (fixture) |
| 68 invite | major | mock has contact-picker phone first, employment type, schedule selector; ours reuses the add-employee form (ФИО first) |

Not captured/verified this pass: refs that the brief excluded. Statuses remain DESIGN_IN_PROGRESS for every screen above; none qualifies for a raise.

## Orders list on DEV device (README #16) — 2026-12-24

DEV capture run 51508655915 (real data) showed a defect the local fixtures hid: a long address wrapped over four lines beside the price column (major). Fixed: address and slot now span the card under the title. Evidence: `ref16_long_address_cmp.jpg` (local harness, 411 dp, before/after), `test/queue_card_layout_test.dart`. Confirmed on DEV by run 51517470021 (`dev/dev_orders_list_run51517470021.png`): addresses take two lines.

## 2026-12-24 ref 53

Day view of «Календарь занятости» (supersedes the «major» verdict for ref 53 in the 2026-12-23 table). Local harness only, no DEV capture; status stays DESIGN_IN_PROGRESS. Evidence: `ref53_day_before.png`, `ref53_day_after.png`, `ref53_day_cmp.jpg` (three compare rounds).

Discrepancies found: blocker - week mode opened the 7-column grid (ref 65), the day timeline sat below the fold; major - no week strip; timeline rows were not placed on an hour axis; summary tiles off screen; major - free slots were offered even when a booking had no duration; minor - refresh icon instead of «⋯», small avatar, unbordered schedule box, single-track mode bar, solid free-slot border.

Fixed: «Неделя» shows week strip, hour-axis day timeline (bookings from `slot` + `slotMinutes`, free slots inside the specialist schedule, else the company schedule) and three tiles on one screen; «⋯» switches to the ref-65 grid and back and reloads; a grid day header opens that day; no free slot or load figure when a duration is unknown.

Remaining deviations: no break row (no break field in the schedule contract, so free time is 3 h 30 min and load 65 %, not 3 h and 75 %); free slots have a clock icon instead of «+» and are not tappable (the partner cannot create a booking); initials instead of a photo (no photo API); service icons come from title keywords; fixture week is 14-20 and 16 December 2026 is a Wednesday (the mock labels it Tuesday); header is taller (shared component); mode bar, strip and navigation are not wrapped in one card; card borders instead of shadows; no status bar in the harness. Ref 65 is not re-verified here and still has no «Настроить график» button.

## 2026-12-24 ref 30

Ref 30 «Отменённый заказ» (cancelled, and the same layout for declined orders). Block order now follows the mock: compact summary (price, status pill), reason / initiator / cancel time as the first card, inline chronology with the closing event highlighted, then the rows «Детали заказа», «Смета», «Комментарии». Data: `GET /partner/booking-requests/{id}/events` and `/estimates`; a missing cancel event shows «Нет данных», a failed load offers retry. Other order states are unchanged. Two compare rounds on the local harness (800x1600, fixtures shaped like the mock, not DEV data). Evidence: `ref30_timeline_before.png`, `ref30_timeline_after.png`, `ref30_timeline_cmp.jpg`, `test/closed_order_test.dart`. Status stays DESIGN_IN_PROGRESS: no DEV device capture yet.

Remaining deviations (minor):
- Summary shows the service title only: the partner contract has no category, so no «Сантехник» line and a generic service icon.
- Reason is the structured category («Изменились планы»), not the mock sentence; free-text reasons never reach the partner. Declined orders have no reason field, so only auto-decline is named, otherwise «Нет данных».
- Chronology subtitles are actor roles (the latest assignment shows the specialist name), not per-event sentences.
- No «…» menu: a closed order has no action to put there.
- The three bottom rows open in place (chevron turns down) instead of navigating; «Детали заказа» holds address, map, executor, stages, photos and master comment. «Смета» and «Комментарии» appear only when an estimate or a customer note exists.
- Header is about 15 dp taller and does not overlap the summary card; side margins follow the 16 dp token; the mock status bar is absent in the harness.

## 2026-12-24 team forms (refs 48, 50, 54, 68)

Local headless harness (`test/team_forms_capture_test.dart`, 800x1600), before and two compare rounds; final evidence `ref{48,50,54,68}_finish_cmp.jpg`. Tests: `test/team_forms_test.dart`. Not checked on a DEV device; statuses unchanged.

| ref | done | remaining deviations |
|---|---|---|
| 48 add | specialization is a drop-down of `GET /api/v1/partner/categories` with free text kept; phone starts with +7; specialization in its own card | no photo and no role cards (no API fields); no country selector; specialization not required; extra experience field; Pro toggle off by default; button follows the content instead of the screen bottom; shared outlined field style |
| 50 edit | stored phone is read-only with a lock (editable while none is stored); specialization drop-down; schedule as title + row opening the editor | initials instead of photo; no employment type or schedule-kind tabs (no API fields); experience and status switches kept, so the save button is below the fold |
| 68 invite | phone first with +7, then name, specialization, experience; send icon; Pro toggle removed from this route; number normalized and format checked before sending | no flag or contact picker; no employment type; no schedule row (the specialist does not exist yet, so there is nothing to open); experience kept |
| 54 orders | shared header (correct brand mark); status marker with check/dot; price, number and slot range from the order; four filter chips fit on the canvas | service tile instead of photo; status names are the real order statuses (no «На паузе»); refresh instead of the overflow menu; fewer cards per screen |

Behavior notes: the lock is a client rule (the API still accepts a new phone), so a mistyped stored number cannot be corrected in this app. A category picked from the drop-down is saved in RU, KK and EN; typed text is saved in the current language only.

## 2026-12-24 refs 41 and 06

Local harness, not a device capture; statuses are unchanged (DESIGN_IN_PROGRESS) pending DEV capture. Evidence: `ref41_finish_cmp.jpg`, `ref06_finish_cmp.jpg`. This section supersedes the two «major» rows for 41 and 06 in the 2026-12-23 table.

**Ref 41 service statistics.** Service-titled card (cover, name, pill, category, price), 7/30/90 pills, 2x2 tiles with orders/revenue in the reference positions, daily chart with round axis, per-day dates and a latest-day bubble, «Последние заказы» from `GET /partner/booking-requests` filtered by `serviceId` (two rows, «Все заказы» lists the rest, a row opens the order). Kept deviations: no «Сегодня»/custom period (`analytics?days` is 7/30/90 only, 90 kept instead); «Переходы в заказ» has no source (the tile is «Завершено»); no previous-period deltas; default period stays 30 days (capture selects 7); order rows show the booked slot, not the creation time (not in the partner list), and the list is capped by the server at 200 bookings ordered by urgency then slot; status badges use design-system colours, icons and wording («Выполнен»); no «⋯» (no action behind it) and no card chevron; the definitions note stays at the bottom; fixture has no cover photo; no back arrow because the screen is the capture root.

**Ref 06 company information.** Back arrow beside a smaller brand mark (compact onboarding steps 05-10), two-line subtitle, dashed logo tile, lavender compact fields, counter inside the description, «Дополнительный контакт (WhatsApp)»; the whole form and «Продолжить» fit the 800x1600 canvas. City is preselected only from the saved profile or when `/setup` offers exactly one active city. Kept deviations: no address locate button (no geolocation in onboarding); the format hint keeps the real rule («рекомендуем», not «минимум»); generic chat glyph instead of the WhatsApp logo; fields are 44 dp high (tap target) so the button sits about 40 px higher than in the mock.

## 2026-12-24 orders review (refs 16, 18, 19, 20, 22–27, 32)

Local harness only (`test/design_capture*_test.dart`, `test/orders_captures.dart`); no DEV capture. Each comparison `ref<NN>_review2_cmp.jpg` (reference, capture, overlay; ref 20 is the left panel of the diptych next to the capture) was opened and checked over two or more rounds. Photo tiles show placeholders because the harness has no network. All eleven screens: Visual = DESIGN_LOCAL_VERIFIED.

Fixed in this pass:

- Shared brief order card (refs 22, 23, 25, 26, 27): price and status on the right; node stepper for refs 24/25 that never breaks a word in the middle (400 dp).
- Ref 16: tabs «В работе» and «Ожидают» on real statuses (waiting = confirmed, assigned).
- Ref 18: «Фото от клиента (N)» from the partner problem-photos endpoints; the executor card opens the employee profile.
- Ref 19: order number in bold, two equal tile columns, taller buttons. The mock text («назначен специалисту… В работе») was false: confirming only accepts the order. The text now says so and asks to assign a specialist.
- Ref 20: confetti no longer touches the seal; visible scallops, row dividers, round call button.
- Ref 22: «Текущий мастер» inside its card, tonal «Заменить»; the current specialist is no longer offered as their own replacement.
- Ref 24: five-step progress card (times from order events), short date and address lines, customer comment and photos after the work blocks.
- Ref 27: the master comment (read only). Ref 32: section titles inside cards, compact spacing, «Добавить комментарий» visible.

Kept deviations (minor, or data the backend does not give):

| Refs | Deviation | Reason |
|---|---|---|
| 16, 18–27, 32 | No service category line; generic service pictogram | partner order view has no category |
| 16, 18 | Status wording, colours and pill icons differ | shared status mapping of the real statuses |
| 16 | Confirm / Decline / Assign buttons on cards; extra «Отменённые» tab; refresh instead of filter | working functions |
| 18, 24 | No chat buttons, no executor photo | no partner chat or specialist photo in the contract |
| 18 | No «Добавить» tile; bottom actions follow the order status | the company cannot add customer photos; server state machine |
| 18 | Map button and inline map only when the order has coordinates | no coordinates in this capture |
| 24 | Customer row with call button stays in the summary | working function |
| 26 | Button «Перенести заказ», shorter note | there is no customer confirmation step |
| 32 | Title shows the order number, not a dispute number; no customer name | contract has neither |


## 2026-12-24 home/team/company review

Local headless harness with test fixtures (not device or DEV evidence). Rounds: before, after, and a third pass for refs 11, 14 and 56; every compare image listed below was opened. Refs 12 and 13 are variants of ref 11 (other quick-action set, a fourth «completed» tile, no promo, different nav labels): the first variant wins and they are merged into 11.

| Ref | Found (severity) | Fixed | Left (recorded) | Verdict | Evidence |
|---|---|---|---|---|---|
| 11 (12, 13) | tall quick actions and one-line labels (major); «latest orders» rows without number, category, category icon (major); hero, promo and card proportions (minor); company name truncated (major, found in round 2) | all; widgets moved to `ui/overview_sections.dart` | nav «Команда/Профиль» vs «Специалисты/Ещё»; trophy for crown; status badges keep icon and app wording; unread dot only when unread exists | DESIGN_LOCAL_VERIFIED | `ref11_review2_cmp.jpg` |
| 14 | header edge, delta arrow, tile shadow (minor); attention rows without category (major) | all; category from the service catalog | no «overdue» row (no contract semantics); waiting minutes only when the order has a decision deadline; figures are fixture values | DESIGN_LOCAL_VERIFIED | `ref14_review2_cmp.jpg` |
| 15 | titles without order number, weak subtitle, filter pills not full width (major/minor) | all | no rows for payments, company approval, new specialist, app update (no feed source); no category in the subtitle (feed has no service id); duplicated back arrow of the mock dropped | DESIGN_LOCAL_VERIFIED | `ref15_review2_cmp.jpg` |
| 47 | status shown as generic badge (minor) | dot pill: active, off shift, inactive | initials instead of photos (no photo in the contract); no white sheet behind search and filters | DESIGN_LOCAL_VERIFIED | `ref47_review2_cmp.jpg` |
| 56 | sheet emblem, close position, text and cancel styles (minor); actions were four loose outlined buttons (major) | all; actions are one icon-row card (`ui/employee_action_list.dart`, also visible on ref 49) | no «Информация/График/Заказы/Действия» tabs: the first profile variant (ref 49, one scrolling profile) wins; edit and deactivate stay the ref-49 bottom buttons | DESIGN_LOCAL_VERIFIED | `ref56_review2_cmp.jpg`, `ref56_review2_actions_cmp.jpg` |
| 63 | camera badge that did nothing (major, dead control); no БИН row (major); extra fields mixed into the main card; save not pinned (minor) | all; БИН/ИИН is read-only from the application view and never sent | no email (not in the profile contract); no logo upload or «…» menu (no action for an active company); city, address and WhatsApp in an extra card; description limit 300 (server) vs 200 | DESIGN_LOCAL_VERIFIED | `ref63_review2_cmp.jpg` |


## 2026-12-24 services review

Refs 33-40 and 42-46 compared with their references at least twice in the local headless harness
(`apps/zangar_business/test/service_review_capture_test.dart`), evidence `ref<NN>_review2_cmp.jpg`.
Not DEV_VERIFIED. Photo areas show placeholders because the harness cannot load the server image URLs.
The shared `BizAppBar` header (back arrow in the brand row, root captures have none) is unchanged.

| Ref | Fixed | Remaining (minor or honest absence) |
|---|---|---|
| 33 | order count and price line from `GET .../stats`, glyph fallback | no «…»; category/refresh actions; chip count badge is plain text |
| 34 | card around the list, icon colours, chevron on the selected row | no «…» menu |
| 35 | three cards, labelled fields, duration row, category banner under parameters | no «Требуется выезд» contract field; description limit 500; required master/hours/included; third type «Везде» |
| 36 | labelled price, visit fee row, add-on rows | fixed/range price cards absent: `PUT .../content` is a full replacement with no partner read side; no commission claim |
| 37 | heading, limits pill, selected count, dashed area, round remove button | no drag-and-drop; 2 MB, WebP allowed |
| 38 | description/type/duration labels and icons | extra hours, master and add-on rows |
| 39 | full-screen gradient; an offer held for moderation is no longer reported as published | vector badge instead of the 3D illustration |
| 40 | «…» menu (status, edit), cards, type wording | icon tiles; gallery strip does not stretch |
| 42 | labelled fields, price and duration side by side, type dropdown, gallery card with badge and add tile | category is optional (no star); extra required fields; smaller tiles |
| 43 | cards, state pill, results card | «Переходы» has no source; no scheduling chevron; archive instead of delete (owner decision) |
| 44 | sheet proportions | none beyond type metrics |
| 45 | archived offers excluded from counts, larger rows | Material category icons; refresh instead of «…» |
| 46 | cover size, state pill aware of moderation, archived hidden | cover smaller than the mock; refresh instead of «…» |

## 2026-12-24 — employee profile tabs (ref 56, owner decision)
The owner chose the four tabs of ref 56 over the single scrolling profile of ref 49 (this replaces the earlier first-variant decision).
Tabs: «Информация» (contacts, main info, specializations, statistics, Pro account, invitation), «График» (effective schedule, activity calendar),
«Заказы» (the employee's orders inline), «Действия» (edit, set up schedule, reviews, deactivate/activate). The counters on «Информация» open the full ref-54 screen.
Also fixed: the schedule appeared twice on one screen; a linked Pro account showed the first step of the linking instructions.
Kept: rating under the name (ref 49 identity card) instead of the right-hand badge; initials instead of a photo.
Evidence (local headless harness): `ref56_tabs_cmp.jpg`, `ref56_tabs_all.png`.

## 2026-12-24 — team list, long names (ref 47)
On a 412dp phone a long name was cut (DEV run 51667012880). The name now takes up to three lines; when its longest word would not fit beside the status, the status and Pro link move under the name. Short names keep the reference layout.
Evidence (local headless harness): `ref47_long_name_cmp.jpg`.
## 2026-12-25 — Direct Payment Mode (ADR 019)
No owner reference shows payments or finance. The screens reuse the visual language of refs 14 (KPI tiles), 16 (one filter row),
19 (confirmation sheet) and 64 (header, white cards). Status: DESIGN_LOCAL_VERIFIED against that language only, not against a
dedicated mock; not DEV_VERIFIED (no device or emulator run). Two compare rounds in the headless harness
(`apps/zangar_business/test/payments_capture_test.dart`, light RU and dark KK).

| Round 1 finding | Severity | Round 2 |
|---|---|---|
| old finance screen: plain app bar, payable/transfer/commission wording, no awaiting state (before) | blocker | replaced in direct mode; the settlement report stays for `mode=online` |
| confirm sheet repeated the method and did not follow the ref-19 two-column panel | major | two-column panel, actual method chosen below |
| dark lilac panels too saturated for muted text | major | deeper tint |
| summary tiles all one colour; filters wrapped to three rows | minor | pastel status tints; one scrolling row |

Evidence: `direct-payment-before-after.jpg`, `direct-payment-round1-cmp.jpg`, `direct-payment-round2-cmp.jpg`,
`direct-payment-settings-order-dark.jpg`. Text and service names in captures are test fixtures.
Deviations: no mock for these screens; EN captures and device screenshots are not taken (RU/KK/EN at 320dp/200% are covered by
widget tests).
