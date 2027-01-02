# ZANGAR-CLIENT: porting Figma V3.1

Owner, 2026-12-31: client screens are ported from V3.1 now, without waiting for the acceptance of the mocks. File
`7kPoFF8gwuCOJSOe2rkZzU`, page "V3.1 — Client" (`127:102716`), read-only. No frame here is `FIGMA_ACCEPTED`: a later
change in Figma can require another round.

Only `apps/zangar_client` changes. Profile, Settings, Notifications and the account row, group and back bar use
ZANGAR-FLUTTER-DS's `zangarV31Theme`, `ZV31AppBar` and `ZV31ListRow` (#1160, #1180); the other screens keep the
current tokens until they are ported.

## Screens

| Frame | Node | Code | Evidence |
|---|---|---|---|
| Profile · Light RU | `127:104268` | `shell/profile_tab.dart`, `account/profile_identity.dart`, `account/account_widgets.dart` | `design_shots_test.dart` P1 `08-profile`, `account_shots_test.dart` `profile`, `profile-dark` |
| Orders · active, done, cancelled | `127:104109`, `127:104120`, `127:104130` | `orders/orders_screen.dart`, `orders/orders_widgets.dart` | `design_shots_test.dart` P1 `07-orders`, `test/goldens/orders-*.png` |
| Notifications | `127:104337` | `shell/notifications_screen.dart`, `verticals/notice_row.dart` | `design_shots_test.dart` P7 `18-notifications` |
| Settings | `127:104349` | `shell/settings_screen.dart` | `design_shots_test.dart` P7 `34-settings`, `account_shots_test.dart` `settings`, `settings-dark` |
| Support · hub, create, my tickets, FAQ | `127:104528`, `127:104537`, `127:104551`, `127:104578` | `shell/support_*.dart` | `design_shots_test.dart` P7 `41-support-hub`, `42-create-appeal`, `43-my-appeals`, `45-faq` |
| Addresses | `127:104305` | `shell/addresses_screen.dart` | `design_shots_test.dart` P7 `19-addresses` |

Each was compared by eye with the Figma screenshot over two rounds, on host captures, not on a device. The row, group
and back bar are the same widgets on the other account screens (privacy, notification settings, my reviews, referral),
which changed with them and are not yet compared with their own frames.

## Deviations

| Screen | Element | Difference | Reason |
|---|---|---|---|
| My orders | colours, font | current tokens, Manrope | not moved to the V3.1 theme yet |
| all | bottom bar | the old one | `ZV31NavBar` has no item key and no wrapped labels, both used by the shell |
| account rows | glyphs | Material icons | `ZV31Icon` has no such glyphs yet |
| account groups | own card, not `ZV31ListGroup` | no dividers | the shared group draws dividers, the Client frames do not |
| Settings | destructive and immediate rows | own row, no chevron | `ZV31ListRow` has neither |
| Profile | direction entries, referral programme | a block below the two groups | real functions the frame does not show |
| Settings | "Навигатор" row | kept after "Тема" | a real preference the frame does not show |
| Notifications | unread dot | on the row's glyph | the server keeps read state, the frame does not show it |
| Orders | help block under the list | kept | the existing way to support from this screen |
| Orders | search field | on all three lists, the frames draw it on "active" only | the server search covers every list |
| Orders | pending order | one more line with the time left for the answer | a real server deadline the frames do not show |
| Orders | direction filter | chips above the cards once another direction has visits | Beauty visits share the list |
| Support · my tickets | row | the message and the reply stay under the status; no order number | the request has no order number; the reply was already shown here |
| Support · my tickets | status words | "Открыто", "Закрыто" | the existing wording |
| Support · create | attachments | photo tiles under the title, not one row | the tiles show upload state, retry and removal |
| Support · create | note on replies, counter | kept | phone notifications are not sent; the server limits the length |
| Support · FAQ | call to action | a button without the tinted box | minor |
| Support · thread | whole screen | not ported yet | shared with disputes, ported with them |
| Addresses | row action | a "..." menu, not a chevron | delete and "open in maps" live there; tapping the row edits |
| Addresses | map preview, "pick on map" row | removed | the frame has neither; "add address" opens the same map-first form |

The V3.1 card has no order number, photo, category or progress steps: the number is read out by screen readers and
shown in the order itself, and the progress stays in the order history. The count of active orders is read out, not drawn.

## Second batch (2026-12-31, host captures only; no DEV captures yet)

The opt-in captures are in `apps/zangar_client/test/v31_*_shots_test.dart`. "Rounds" is how many compare rounds
were done against the frames; `AGENTS.md` asks for two, so a row with one round is not accepted.

| Screens | Frames | Code | Rounds |
|---|---|---|---|
| Home, scrolled home, tab bar | `127:102836`, `127:102892` | `shell/super_home.dart`, `shell/v31_nav_bar.dart`, `home/` | 2 |
| Services, search, search empty, section, category, service details | `127:102943`, `127:103001`, `127:103095`, `127:103148`, `127:103233`, `127:103270` | `verticals/services_hub.dart`, `search/`, `shell/catalog_*.dart`, `service_details/` | 1 |
| Checkout: details, address, address search, order placed | `127:103357`, `127:103397`, `127:103496`, `127:103507`, `127:103554` | `checkout/` | 2 |
| Order hub | `127:103617`-`127:103682`, `127:103763` | `orders/order_hub.dart` | 1-2 |
| Estimate, decline, manage, cancel, reschedule, review, orders empty | `127:103853`, `127:103868`, `127:103799`, `127:103813`, `127:103830`, `127:104226`, `127:104243`, `127:104140` | `orders/` | 2 |
| Dispute form and thread, order payment | `127:104005`, `127:104020`, `127:103902`-`127:104075` | `ui/feedback_section.dart`, `disputes/`, `payments/` | 1 |
| Edit profile, favorites, language, theme, notification settings, marketing, privacy, legal, delete account, security, payment history and methods, sign-out, guest profile | `127:104294`-`127:104621` | `shell/`, `account/`, `favorites/`, `security/`, `payments/`, `legal/`, `marketing/` | 2 |
| Beauty appointment and final amount | `9037:173843`, `9037:173912`, `1280:216029`, `127:104955` | `beauty/appointment_screen.dart`, `beauty/final_price.dart` | 2 |

Main deviations: no category photos or 3D art that the data and assets do not provide; the chat screen is in
`packages/zangar_chat` (see "Order chat" below); the Beauty app follows the owner's rule (a visit completes without the
client's confirmation), not the older frame text.

Not ported: city picker, address form, onboarding and sign-in, system states, Beauty salon, catalog, booking,
reschedule and review screens, guest orders.

## Beauty screens (2027-01-01, host captures; capture test `test/v31_beauty2_shots_test.dart`)

| Screens | Frames | Rounds |
|---|---|---|
| Catalog, salon services and masters, confirm, orders cards, reschedule | `127:104758`, `127:104809`, `127:104828`, `127:104905`, `127:105031`, `127:104988` | 2 |
| Filters, salon reviews and info, time, review, favorites, invite | `127:104788`, `127:104844`, `127:104861`, `127:104880`, `127:105018`, `127:104328`, `127:105039` | 1 |

Deviations: time and specialist have their own screen; filters are a full screen with category chips; no opening
hours on cards and no specialty or rating on specialists (not in the API); the invite screen omits the frame's
"phone must match the sign-in number", which the server does not check (a design error to correct). Not restyled:
own review, payment section, cancel dialog (`127:105008`), Beauty notifications (`171:306382`).

## Entry screens and states (2027-01-01, host captures; `test/v31_entry_shots_test.dart`; 2 rounds against section overviews)

Splash `127:102718`, welcome `127:102731`, city `127:102740`, sign-in sheet `127:102754`, phone `127:102767`, code
`127:102778`-`127:102800`, registration `127:102812`, signed out `127:102825`, address form `127:104315`, empty and
offline `127:104674`, direction closed `127:104698`, session expired `127:104716`. Only the address frame was opened
at full size, so the others are not accepted yet.

Deviations: no 3D art; welcome `127:102731` is the single screen of the frame with its photograph (no language switch,
dots or register line); the light "Continue" on the code
screen stays enabled with empty cells, because `scripts/dev-login-capture.py` taps it before typing (the script
still looks for the old colour and ZANGAR-QA is updating it);
the address map opens on demand and delete has no confirmation; app lock screens live in `packages/zangar_app_lock`.

## Dispute on an unfinished order, A1 (2027-01-01, host captures, RU Light; `test/v31_a1_shots_test.dart`; 2 rounds)

Frames `127:103664`, `9417:174042`-`9417:174668` (entry, form, open own and partner, threads, completed, cancelled,
rejected). The app offers the dispute from the order status, because the server's `actions.dispute` covers only
completed orders. Deviations: the hub keeps its existing layout and estimate dock; no proposed amount on the facts
card (not in the order detail); no "order again" on a cancelled order. Not done: dispute entry on the estimate screen,
own text for `dispute_resolved` and `dispute_rejected` notifications, a live DEV run.

## Remaining screens (2027-01-01, host captures, RU Light; `test/v31_rest_shots_test.dart`; 2 rounds)

Beauty cancel `127:105008`, payment `127:104955` and disputed `127:104976`, notifications `171:306382`, guest orders
`127:104162`, home loading, error and offline `127:104636`, `127:104643`, `127:104674`, order not found `127:104733`,
guest home `127:102864` (unchanged). Own review inside a visit has no frame (gap).

Deviations: the cancel dialog keeps the reason field; "confirm completion" stays; notices show service and time; glyphs
instead of 3D art; guest home differs from its frame. Still on the older tokens: parts of `orders/`, `ui/components`,
`ui/ref_widgets`, the support photo picker, splash and vertical cards.

instead of 3D art; guest home differs from its frame. The older-token files left at that date are covered
under "Older tokens removed" below. Chat waits for the shared components.

## Chat threads and DEV-review polish (2027-01-01; `test/v31_chat_shots_test.dart`; host captures, RU Light)

Dispute thread `127:104020` and support thread `127:104559`, `171:367598` on the shared `ZV31ChatBubble`,
`ZV31Composer` and `ZV31SectionHeader` (2 rounds). Reviews `127:104252` and addresses `127:104305` (2 rounds), orders
`127:104109` and profile `127:104268` (1 round). Order cards now use the short relative date; the support thread is
ported (this replaces the two older notes saying otherwise).

Dispute and support bubbles use the soft style the Client frames draw (`ZV31BubbleStyle.soft`, #1250). The composer
is the soft one (`ZV31Composer(soft: true)`). The order chat is described under "Order chat" below. Deviations: "add message" step and camera button stay; tab "Services"
keeps the Material glyph.

## Search, security and cancelled orders after the DEV review (2027-01-01; `test/v31_search_shots_test.dart`; host captures, RU Light, 2 rounds)

Search `127:103001`: title over the tab bar (Services selected), no back arrow or city chip, chips without counts,
"Найдено: N", cards with a 96 dp picture, the category name and the price, no heart (saving stays on the details
screen). Back is the system Back or the iOS edge swipe; a tab closes search and switches the shell. The city is
chosen on Home or Services. Security `127:104502`: the phone row shows for a verified number, this phone first and
the rest by last activity. Orders `127:104130`: "Не принят", and a reason wraps in full.

Deviations:

- The session API returns only id, IP address, start, last access, apps and "current". It has no device name, system
  or browser, so another session is "Другое устройство" with the app and address under the date (the frame writes
  "Chrome · Windows"). This phone's "Android" or "iOS" is known to the app itself.
- The biometric lock and diagnostics rows stay on Security (real functions, not on the frame).
- A category with no title in the Home answer leaves the line out. A "Фильтры • N" link appears while filters are on.
- Search cards keep the border of the shared app card; the Services tab keeps the Material grid glyph.

Order screen `127:103682`: one master row. While the chat is open, the chat card is that row (it was drawn twice on
DEV run `53082176370`). Finished orders and the flat row are closed by "Order chat" below.

## Home (2027-01-01, host captures, RU Light; `test/v31_home_shots_test.dart`)

Frames `127:102912` (two directions), `127:102836` (one direction, active order), `127:102892` (scrolled). The last two
compare rounds were side by side with fresh frame exports. Not captured on DEV, dark theme not compared. The category
pictures in the captures are the DEV seed files, passed with `ZANGAR_PHOTOS`; the app ships none of them.

Data gaps (the card or circle stays honest, nothing is bundled instead):

- `/api/v1/verticals` has no picture, so the direction cards are a plain dark ground, not photos;
- the Home answer has no category picture, so Home also reads the catalog category list (`imageUrl`), one more request;
  without a picture a circle shows the category glyph.

| Element | Difference | Reason |
|---|---|---|
| Section order | the server (Control "Главный экран") decides; categories alone are held under the directions | reordering is a Control function. The DB seed (`V82__home_management.sql`) still says popular, masters, seasonal, offers, recommended, recent, repeat; the frames need popular, repeat, offers, masters, seasonal. Only the app fallback follows the frames |
| Category label | a trailing "(...)" is dropped in the circle ("Климат (кондиционеры)" is "Климат") | the frame's short name; the full name is the spoken label and the catalog title. With large text the grid takes 3 or 2 columns; a word wider than half the screen would still break |
| Categories | at most 7 server categories, then "Все" | two rows of four; the rest are behind "Все" |
| Hero banner | kept | Control marketing with its own actions and view/click events; no other entry |
| "Рекомендуемые", "Недавно" | kept, as flat rows | curated in Control, and view history: no other entry |
| "Новые услуги" | removed from Home | automatic list; every service is in the catalog |
| "Оплата после работы" | removed from Home, stays on "Сервисы" | not in the frames |
| Search filters | button removed | the frames have none; the catalog search screen keeps the filters |
| Favourites | no heart on popular cards and rows | service heart on the service page; the master heart moved to the master profile |
| Offer card | old price struck through; flat border, no shadow | reads as an old price without relying on size |
| Active order | "Сегодня, 14:00", not "сегодня 14:00" | the order cards' time format; the order number is read out, not drawn |
| Repeat date | the year is added when it is not the current one | otherwise ambiguous |

## Order chat (2027-01-01; `test/v31_chat_shots_test.dart`; host captures at 390x844, RU Light, 2 rounds)

Frames `127:104182`, `127:104205`, `171:306150` and the master row of `127:103682`. The look is opt-in:
`ChatSoftLook` in `clientTheme` (`packages/zangar_chat`); Pro does not set it and looks as before. Name in the
header with the order number under it, soft bubbles with time and receipt inside, plain day line, a short thread
starts at the top, soft composer, tinted closed footer, and one flat master row with "Чат" on the order screen
(also on a finished order). Not captured on DEV, dark theme and KK/EN not compared visually.

Deviations:

- Quick replies are not on the frames but are a real function: they stay above the field.
- A failed own message stays on the own side in the own colour. Frame `171:306150` draws it white on the other
  side, which would read as the other person's message.
- `ZV31ChatBubble` hugs its text up to 300 dp and writes the meta line in the caption style; the frames draw 270 dp
  bubbles with a 12 px meta line. The component has no such variant.
- The offline banner stays when there is no connection (real behaviour, not drawn).
- The order row keeps the master's specialty as a second line and the unread counter on the avatar (real data).
- Loading, failed, revoked and empty states have no frame and are unchanged.


## Older tokens removed (2027-01-01, host captures, RU Light)

Orders list, order history, review, work result, cancel, reschedule, estimate and dispute form; payment headers;
master profile; support request; draft photos; thread states; reviews, referral, direction cards, pay banner,
avatars, brand tiles and the address map.

Compared twice with frames: review `127:104226`, history `127:103985`, reschedule `127:103830` (second round only
on the shared day chip and time slot). Compared once: work result `127:103878`/`127:104084`, dispute header
`127:104020`, support request `127:104537`, master `127:103120`, orders `127:104109`. No frame, restyled on tokens
only and not visually reviewed screen by screen: work report, destination and master location cards, contact sheet,
order documents and photos, estimate, payment screens, referral, reviews, direction cards, pay banner, address map,
thread states, draft photos (captured on the support request only).

Deviations:

- Review keeps the longer criteria texts, the specialty and service under the name and the 0/500 counter (server
  limit); chosen photos are tiles above the "add photo" row.
- Work result has no master avatar or comment time; the agreed sum shows only when the order has a price.
- The dispute header card has only "reason" and "status", as the frame draws; the service and order number line is gone.
- Master profile: the heart stays in the app bar (not on the frame), service cards have no heart (as the frame draws);
  tile labels are "отзывы" and "опыт, лет" to avoid plural forms.
- Support request keeps the counter and the note about where the answer appears.

Still on the older names: `ui/components` (`SkeletonBlock` uses `ZangarColors`, which is filled from V3.1;
`DayChip` and `SummaryRow` are unused but listed in the design-system registry), `ZHomeColors.favorite` in the salon
list card. Scaled `ZHomeScale` layouts remain on several screens; their colours are already V3.1.

## Dispute thread (127:104020)

The composer is shown at once; the «Добавить сообщение» button came from the removed old reference. The description bubble shows no time when the server has no message row for it: the dispute contract has no creation time. Not yet verified on DEV.

## Shared V3.1 components (2027-01-01; host captures, RU Light; 2 compare rounds)

`ZV31Rating` / `ZV31RatingInput`: service details (`127:103270`), salon header (`127:104809`), review form
(`127:104226`), visit review (`127:105018`), my reviews (`127:104252`). `ZV31Banner`: checkout slot taken
(`127:103429`) and send failed (`171:306454`), order cancel (`127:103813`), rejected payment and payment detail
(`127:103956`), legal document (`127:104454`), stale Home data (`127:104691`), Beauty slot taken (`127:104919`) and
payment disputed (`127:104976`). The review count on service details and the salon header lost its parentheses, as
the frames draw it. The rating input has no per-star keys; tests use `test/support/stars.dart`.

Not swapped:

| Component | Where | Why |
|---|---|---|
| `ZV31TimelineItem` | Order placed (`127:103554`) | no subtitle: the confirmation state and the timing of the next steps would go |
| `ZV31TimelineItem` | Order history (`127:103985`) | no detail line (reason, new time) and no failed step marker |

Deviations: the slot-taken, send-failed, Beauty slot-taken and stale banners keep the existing texts (one sentence,
where the frames write a title and a sentence); "Повторить" stands under the send-failed and stale banners.


## Order cards on `ZV31OrderCard` (2027-01-01; host captures, RU Light; 2 compare rounds)

Frames `127:104109`, `127:104120`, `127:104130`, `127:105031`. Home service cards and salon visit cards are the shared
card; the price moves under a long title or with large text. Checked at 320 and 360 dp with 200% text
(`test/order_card_text_scale_test.dart`). Not captured on DEV.

| Element | Difference | Reason |
|---|---|---|
| Reason, auto-decline and final price | their keys (`order-cancel-reason`, `order-auto-declined`, `order-final-price`) wrap the whole card | the shared card takes plain strings for the meta line and the price |
| Pending order | the time left for the answer is a second meta line | a real server deadline the frames do not show |
| Salon visit date | "Сб 5 дек., 14:00" with the dot and no "Сегодня" | the existing Beauty date text is kept |
| Mixed list | a home service card shows master and address, not "Дом и ремонт" | the master and address are real data of the order |

## Compared after the recolouring (2027-01-01; `test/v31_compare_shots_test.dart`; host captures at 390x844, RU Light)

| Screen | Frames | Rounds |
|---|---|---|
| Payment: choose, pay and confirm, claim dialog, partner instruction | `127:103902`, `127:103934`, `127:103950`, `171:367649` | 2 |
| Payment detail: a sent return, a rejection | `127:103971`, `127:103956` | 2 and 1 |
| Online payment: checkout, success, failure | `127:104046`, `127:104066`, `127:104075` | 2 |
| Issued estimate (the approval `127:103853` was looked at again, unchanged) | `171:306219` | 1 |
| Closed direction | `127:104698` | 1 |
| My reviews, checkout address with the map | `127:104252`, `127:103507` | looked at, unchanged |

No frame, unchanged: referral, the contact sheet, the destination and master location cards, the work report (stages
and master's comment), the "pay after the work" banner on Services, the thread's loading, failed, revoked and empty
states, payment awaiting and confirmed on the payment screen. The frame "Service reviews · all" (`171:306067`) has no
screen in the app.

Deviations:

- No QR picture on "pay and confirm": the payment contract carries only the partner's instruction text.
- The method and the recipient stand with the amount, and the title stays "Оплата заказа" (the DEV capture walks by it).
- The partner's instruction also stands under the method list, before a method is chosen.
- "Детали платежа", "Сообщить о проблеме с оплатой" and "История платежей" stay under the payment (real functions).
- The claim dialog, the rejection banner and the direct-payment note keep their longer texts.
- A rejected payment shows on the payment screen and on the detail; the detail keeps the payee, commission, status and
  receipt note, and its button is "Перейти к оплате" (the report is made on the payment screen).
- History steps keep a line with the time, who, the sum and the reason under `ZV31TimelineItem`.
- Online payment lists the saved methods on the screen instead of one "Способ оплаты" row, keeps "Безопасная оплата",
  has no test-mode banner and keeps the history link.
- Estimate approval (`127:103853`): the dock has "Подтвердить смету" and "Отклонить" as drawn; both decide every waiting
  line. A per-line "Отклонить" appears only when several lines wait, and each line keeps its status. Below a line the
  screen lists the positions the master entered (real data the frame does not draw). "Обсудить изменения" is gone.
- Closed direction: no illustration, the title names the direction (Home has no app bar to name it).
- Order documents stay two rows with their own state and sum on the history screen; the hub's one row leads there.
- Not captured on DEV; dark theme and KK/EN not compared.

## Last four Home Services frames (2027-01-01, host captures, RU Light; `test/v31_rest_shots_test.dart`, `test/design_shots_test.dart`)

- Category `670:657452`: a Home or hub tile (and a category link) now opens `shell/category_screen.dart`: back, the
  category name, its services. Search and chips stay in the full catalog. The card also shows the description, rating
  and favourite the server sends (2 rounds).
- Offline `127:104674` (`shell/offline_screen.dart`): with nothing to show (no earlier data, no cached categories) it
  covers the whole screen, header and tab bar included, with the frame's own art (`assets/offline/art.png`, exported
  from the node). Data already shown keeps the inline block. Dark theme uses the raised surface for the disc.
- Home loading `127:104636`: matches; the city name appears only once the server has named it.
- Notifications `127:104337` (`shell/notifications_screen.dart`, on the shared account widgets): no "Прочитать все",
  opening the screen marks them read; unread dots are kept.
- Not captured on DEV; dark theme and KK/EN not compared for these four.

## Order history `127:103985`

The history is its own screen (`orders/order_timeline_screen.dart`), opened from the order's "История заказа" row as
on `127:103617` and `127:103682`: events, photos by stage, documents. Deviations: event times keep the date (an order
spans days), event names are the existing ones, and the photo and document blocks say so when the server has none.
The "Документы заказа" row is shown once work is finished. Host captures only.

## Services tab `127:102943`

What the frame does not draw is gone (owner, 2027-01-01): the pay banner and the city row. The direction cards are the
Home ones with the frames' photos (`127:102943` alone, `127:102912` with both directions), the search hint and section
title are the frame's, tiles show the catalog's picture and a long word shrinks instead of breaking. Host captures only.

## Service details `127:103270`

The pay note is one paragraph with the frame's wording and the button says "Выбрать время и заказать". The master
row has the frame's chevron and opens the master's profile. Deviations: the server's
description and its third benefit stay, the description below the master so the frame's blocks keep their order.
The photo is taller than in the frame (`ZServiceGallery` is shared; its ratio is not changed here), so the master row
stays below the fold on a small screen. Host capture only for this change.

## Unmocked elements removed (owner, 2027-01-01)

Where an earlier section lists an element as "in the app, not in the frame", this section wins.

- Profile, settings, security, notifications, support, addresses: the invite-code and referral rows (the referral screen
  is deleted), unread dots, the maps menu of saved addresses, explainer texts, ticket previews and the extra buttons are
  gone. Kept: the salon contact removal (now under Privacy, consent) and the navigator row while a choice is remembered.
- Home: banners, "recommended" and "recently viewed". Details: the transparent-price benefit and the master's rating
  figures. Category: description, rating, heart. Search: card ratings, filter count.
- Orders and order hub: help block, direction chips, countdown, calendar, address block, work stages, problem photos,
  review block, promo card.

Host tests only; not captured on DEV, and not every screen had two comparison rounds.

## ZANGAR-FIGMA findings, 2027-01-02

- Payment history: the amount is a column on the right of the title.
- Phone step `127:102767`: no language switch (welcome and Settings keep the choice). The country selector of the shared
  `ZangarPhoneField` stays: it is `packages/zangar_phone_signin`, and without it a foreign number has no picker.
- Favorites empty `171:305687`: the frame's words, no glyph.
- My appeals `127:104551`: the V3.1 segmented control. Support request `127:104559`: no photo button (the dispute
  `127:104020` keeps it), filled field, no category line. Empty favorites stands under the tabs.
- Order placed `127:103554`: the frame's texts, no sub-lines, "now" beside the last stage reached. Checkout
  `127:103357`: a busy slot is only struck through (the word stays for screen readers).
  The map buttons on the order-placed screen are removed (not in the frame). The day strip covers the server's
  60 days, so the calendar link is gone. Address `127:103507`: the frame's title and button, no chevron.
- Reschedule `127:103830` and cancel `127:103813`: the frame's button, hint and warning texts; no character counter
  (the 500-character limit stays).
- Direct payment `127:103902`: no history link (history stays in the profile) and no partner text before a method is
  chosen; the frame's one-paragraph note. The promo code card stays although the frame does not draw it: the owner
  decided on 2026-12-30 that promo codes work in Direct Payment Mode.
- Notifications `127:104337`: "Прочитать все" on the first day's line while something is unread; opening the list no
  longer reads it.
- Orders empty `127:104140`: the frame's illustration (`assets/orders/empty.png`, exported from the frame).
- Phone sign-in `127:102767`: one plain field with a phone glyph, no country picker (another country is typed with
  its "+"); the Passkey button has the frame's lock glyph.
- Checkout `127:103357` is one screen: the address page (`127:103507`) opens from its row and closes back to it, and
  the confirmation step is gone. "Описание и фото" opens a page with the description and photo fields; that page has
  no frame of its own. "Оплата после работы" only informs, so it has no chevron. No "Промокод" row: a promo code can
  be applied only once the price is agreed, on the payment screen. The price bar has no information button. Host
  capture, RU Light; no DEV capture.
- Splash `127:102718`: three soft circles, tagline and dots as drawn; the native Android launch window and the Android
  12 splash use the same ground instead of white (not verified on a device: APK builds run on main). Splash and signed
  out `127:102825` use the app's current Z mark: the frame's new mark is a proposal the owner has not approved.
- Address form `127:104315`: no address comment (a saved one is kept on save; the checkout address page still edits
  it) and the label "Кв. / офис".
- Appeal with attachments `171:305903`: attach row, thumbnails below it, then the camera and gallery tiles (the source
  sheet is gone); the description starts at one line.
- Favorites `127:104328`: the «Мастера» tab lists `GET /api/v1/me/favorite-masters` in the app's city, loaded when the
  tab is opened; «Убрать» unmarks. The frame draws no master row, so it mirrors the service row (photo, name, rating).
  The salons tab of Beauty shows only when a salon is saved (the frame draws none).
  On DEV the masters tab needs the Home Services deploy of #1571.
- New appeal `171:305903`: no × over an attached photo; a tap on it removes it (a failed upload keeps the ×, as a tap
  there retries).
- Code entry `127:102778`: «Продолжить» stays disabled until every digit of the server's challenge is typed.
- Security `9664:179063` (accepted by the owner, relayed by ZANGAR-ORCHESTRATOR): the biometric lock is the last row of
  the sign-in card, with a shield glyph, not a card of its own.

## Beauty salon screens, second pass (2027-01-02, host captures, RU Light; `test/v31_beauty_shots_test.dart`, `test/v31_beauty2_shots_test.dart`, `test/v31_home_shots_test.dart`; 2 rounds against full-size frames)

Catalog `127:104758`, filters `127:104788`, salon `127:104809`, `127:104828`, reviews `127:104844`, info `127:104861`,
invite `127:105039`, and the direction cards of Home `127:102912` and Services `127:103172`.

Brought to the frames (this replaces the Beauty notes above on the same points):

- Catalog: no city in the bar (the city is chosen on Home), no heart on a card (saving is on the salon's «Инфо»), one
  line of rating and distance without the address, 88 dp picture, card shadow, no «от» note, chip spacing.
- Filters: radio size and heading spacing.
- Salon: no «от» and payment notes under the services (the time and confirm steps say both before booking); a review
  is the name, the score and the comment only; info hours without spaces, no chevron on «В избранное».
- Invite: large round picture, title and note sizes. Services: paired direction cards are 112 dp.

Kept, or not drawn for lack of data:

- Catalog chip «Топ-рейтинг» is not drawn: the public search has no minimum-rating filter, and rating is already the
  default order. «Открыто до …» is not on a card: the list answer has no working hours.
- No specialty or rating on specialists, and no chevron: a tap picks the specialist in place, marked with a tick.
  «Любой свободный» keeps its glyph.
- Reviews have no author name in the API: the specialist's name, or the service, heads a review.
- Invite: a glyph instead of the 3D art; the frame's phone-match sentence stays left out (the server does not check it).
- Favorites `127:104328` draws services and specialists only; no V3.1 frame has salons (`CL-BE-034`, `CL-BE-035`).
  The «Салоны» tab, with its address, rating and heart, is unchanged, as the only list of saved salons.


## Beauty booking and visit screens against V3.1 (2027-01-02; host captures, RU Light; 2 compare rounds)

Frames by `docs/design-system/v3.1/screen-node-map.json` (CL-BE-*): time `127:104880`, slot taken and no time
`127:104919`, confirm `127:104905`, appointment `127:104938`, `1280:216029`, `171:306559`, payment `127:104955`,
`1486:525177`, `1486:525253`, `127:104976`, final amount `9037:173843`, `9037:173912`, cancel `127:105008`, reschedule
`127:104988`, review `127:105018`, orders `127:105031`, notifications `171:306382`. Captures:
`test/v31_beauty_shots_test.dart`, `v31_beauty2_shots_test.dart`, `v31_rest_shots_test.dart`. Where an earlier section
differs, this one wins.

Removed as not drawn: on a visit the address, map and calendar buttons, specialist, duration, time row, cancel reason
and "confirm completion" (a visit completes without it); the payment block before the visit is over and after the
payment is claimed; the reason field of the cancel dialog; address and duration on confirm; the service lines on
reschedule and review; the specialist on the order card.

Kept although the frame does not draw it:

- Time and confirm: the note on a "from" price and, on a booked "from" visit, the same note; the price rises only
  with the client's consent.
- "Оценить визит" on a claimed, confirmed or disputed payment: the visit screen is the only way to review.
- Disputed payment: the method pills (the only way to change the method) and the salon's reason.
- The applied or enterable promo code on a visit (owner, 2026-12-30: promo codes work), the discount line, own review
  inside a visit (no frame).
- No free time: the days and specialist stay above the frame's block, so another day can be picked.

Gaps: the feed carries no salon name or visit time, so a notice takes them from the loaded visit and otherwise shows
the service and event time; the salon chat does not exist, its row only says so. The visit time keeps the dot of the
short month ("30 дек."). "К визиту" after a declined amount shows the visit; the declined card returns on the next
opening while the visit is unpaid. Not captured on DEV; KK/EN and dark theme not compared with frames.
