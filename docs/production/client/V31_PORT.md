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
| Notifications | "Прочитать все" | not drawn | opening the screen already marks everything read, so it would do nothing |
| Notifications | unread dot | on the row's glyph | the server keeps read state, the frame does not show it |
| Orders | help block under the list | kept | the existing way to support from this screen |
| Orders | search field | on all three lists, the frames draw it on "active" only | the server search covers every list |
| Orders | date | "7 декабря, 14:00", not "Сегодня" or a weekday | no relative-date formatter yet |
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
