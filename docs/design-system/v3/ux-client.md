# Client V3: final UX audit

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page "V3 — Client" (`81:229`). Judged as a customer in Almaty and as a product designer. Only this page was edited; no shared components, app code or commits.

Method: screenshots of frames, a walk of the prototype reaction graph (shortest tap paths from the flow starts) and script checks. Presentation mode cannot be run from here, so motion, overlays, scroll feel and real tapping are not verified.

## Verdict

The order path is short and clear, the order hub always says what happens next, and errors and empty states are designed. The weak spot was discovery: the first screens showed four categories out of nine. That is fixed. Against strong commercial apps the gaps are content depth (one worked category list and one service), a tablet layout that is mostly a centred phone column, and several secondary actions that do nothing in the prototype.

## Scenarios and tap counts

Taps exclude typing and auto-advance.

| Scenario | Path | Taps |
|---|---|---|
| Open a popular service | Home, service card | 1 |
| Open a category | Home, category circle | 1 |
| Order a service | Home, service, "Выбрать время и заказать", "Отправить заказ" (date and slot preselected) | 3 (4 if the slot is changed) |
| Guest order | Service, order, sign-in sheet, phone, 6-digit code | 2 to the gate, then sign-in |
| First sign-in, existing user | Welcome "Войти", phone, code | about 2 plus input |
| First sign-in, new user | as above, then consent and "Создать аккаунт" | about 4 plus input |
| Track an order | Home live card (1) or bell, notification (2) | 1-2 |
| Approve estimate | Bell, notification, estimate, confirm | 2 to the estimate |
| Pay (direct to partner) | Estimate, work result, agreement checkbox, "Подтвердить выполнение", payment method, QR, "I paid" | 7 to the method from Home |
| Review | Paid hub, "Оценить мастера", send | 3 to the review screen from the shortest path |
| Cancel / reschedule | Live card, "Изменить или отменить", action | 3, then confirm |
| Support from an order | Live card, "Нужна помощь?" | 2 |
| FAQ | Profile tab, Support, FAQ | 3 |
| Profile edit, addresses, language | Profile tab, row | 2 (address form 3) |
| Report a problem (dispute) | Bell, order, result, "Сообщить о проблеме" | 4 |

Back or cancel exists on every secondary screen checked. No frame is without an exit and none is unreachable.

## Findings

No blockers.

### Major

| Finding | State |
|---|---|
| Services hub offered 4 category cards and one row; Repair, Furniture assembly, Appliances and Other could not be reached | Fixed |
| Home showed 4 categories | Fixed |
| "Дом и ремонт" card was dark and muddy, the weakest element of the first screen | Fixed (lighter gradient, lower card) |
| Saved card and "Добавить карту" shown, although the default direct mode has only payment history | Fixed |
| Salons favorites tab and salon contact privacy shown in Production frames (Beauty is not active) | Fixed |

### Minor, fixed

- CTA "Отправить" was unclear; now "Отправить заказ" (RU/KK/EN).
- The work result screen lacked the app's required agreement checkbox. Restored with the app's wording (`workAgree`, RU/KK/EN) in light, dark, KK and EN; "Подтвердить выполнение" is disabled until it is checked. The checked state is a separate frame (`110:195166`, dark `110:195234`, KK `110:195300`, EN `110:195366`), so the checkbox toggles in the prototype.
- Consent checkbox was pre-checked; now unchecked and "Создать аккаунт" is disabled, as in the app.
- Problem photo was a living room and an order history had a drill photo for a tap job.
- No support entry from the en route, estimate, confirm, pay, awaiting and paid hub states; added "Нужна помощь?".
- Wording of the declined order date (RU, KK, EN) and status chip colour.
- Account deletion text mentioned saved payment methods.
- 200% services hub broke words ("Сантехн/ика"); now one column.
- Tablet app bar title was not aligned with the content column.
- Screens that grew past the viewport now scroll (22 bodies).
- Photo counter left the screen by 3 px on the 200% service details.

## What changed

- Home (returning, guest, DEV) in light, dark, KK and EN: seven real categories plus "Все", which opens the services hub.
- Services hub in all four sets: all nine real categories with photos in a three-column grid; the separate "Мелкий ремонт" row is gone.
- Size frames: 320 shows five categories plus "Все" at 13 px; tablet shows two rows of four; 200% uses two columns on Home and one in the hub.
- Payment history, favorites, privacy, delete account, registration, checkout and order list texts as listed above.

Category names follow the app's catalog migrations; "Мелкий ремонт", "Другие услуги" and the KK/EN names should be checked against the running API.

## Checks after the last edit

536 frames, 496 in the prototype: broken targets 0, frames without exit 0, unreachable 0, reactions without a target 0, clickable nodes under 48x48 0, content past the frame width 0, overlapping body blocks 0, overlapping frames in a section 0, long content without scroll 0, missing fonts 0, placeholder strings 0. The eight work result frames were checked by screenshot. Contrast was not rerun; the previous audit found only disabled items and the status bar on photo screens below AA.

## What remains

Design:
- Tablet is a centred column, with large empty space on Home, Orders and Profile.
- 320: in Orders the date nearly touches or passes the card padding, and the segmented control reaches the edge.
- 200%: the search placeholder is truncated and the first screen holds little besides the hero and categories.
- Payment and confirmation texts say "бизнес" and "партнёр" (the app's own wording); for a customer "мастер" or the company name reads better.
- Splash has page dots that suggest a carousel; theme is "Системная" in one place and "Как в системе" in another.
- A notification about an estimate points to a completed order number (sample data).
- "Чат" on the master card duplicates "Написать мастеру".

Prototype:
- Every category opens the plumbing list; only one service has a full path.
- No reaction on: FAQ collapsed questions, "Прочитать все", "О приложении", service reviews "Все", passkeys, review "Добавить фото", support "Прикрепить файлы", partner instructions, estimate and act documents, favorites tabs, closed tickets, salon route and share.
- The registration consent checkbox does not toggle; the disabled "Создать аккаунт" still advances when clicked.

Product parity:
- On the work result screen the app labels the dispute button "Есть замечания" (`workRemarks`); V3 says "Сообщить о проблеме". Use the app's label in Flutter unless the change is intended.

Shared components (not edited, report to the owner of the library):
- V3/AppBar header action label is 19 px; V3/Segmented is 40 px high and has no narrow-width behaviour.
- V3/CategoryCircle needs a 13 px minimum label and a flexible width; the 320 and 200% frames use detached or resized copies.
- V3/CategoryCard needs a compact size; the hub grid uses detached copies.
- Image buttons on service photos are faint.

## Not verified

- Presentation mode.
- Dark, KK and EN were viewed on a sample of 20 screens each; the rest rests on the script checks and on mirrored structure.
- Sizes and 200% text exist for eight screens only, in RU light.
- Flutter behaviour and live API data.

## Prototype starting points

Main RU light flows:

| Flow | Node | URL |
|---|---|---|
| Order a home service | `81:823` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?node-id=81-823&starting-point-node-id=81-823 |
| First launch and sign-in | `81:7762` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?node-id=81-7762&starting-point-node-id=81-7762 |
| Guest sign-in before checkout | `81:7879` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?node-id=81-7879&starting-point-node-id=81-7879 |
| System and server states | `91:77862` | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?node-id=91-77862&starting-point-node-id=91-77862 |

Other variants (same URL pattern):

| Flow | Dark | KK | EN |
|---|---|---|---|
| Order | `91:78561` | `91:86247` | `91:94110` |
| First launch | `91:78153` | `91:86130` | `91:93993` |
| Guest sign-in | `91:78269` | `91:86166` | `91:94029` |
| States | `91:85763` | `91:88249` | `91:96112` |
