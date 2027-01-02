# ZANGAR V3 prototype QA baseline (Figma Presentation)

Status: FINAL for V3. The V3 run is closed; the next run is on the V3.1 pages after the fix round.
File 7kPoFF8gwuCOJSOe2rkZzU, headless Chromium, public Presentation link, no Figma login, Figma read-only, run 2026-12-30.
Scope: frames reachable from the RU light flow starting points. Pages: Client 81:229, Business 81:238, Pro 81:237, Control 81:6291.

## 1. Totals per app

"Link" = a configured reaction (tap, back, after-delay). "Dead" = an element whose name looks like a control (button, chip, row, cell, toggle, tab ...) with no reaction; it was clicked and nothing happened. Passed = Presentation went to the configured destination. Passing is not the same as correct: see section 3.

| App | Frames exported | Tests | Links clicked | Passed | Real failures | Crawler artefacts | Unresolved / not clicked | Dead controls | Dead candidates not judged |
|---|---|---|---|---|---|---|---|---|---|
| Client | 128 | 849 | 569 | 549 | 4 | 0 | 16 (15 back without predecessor, 1 setup) | 273 | 7 |
| Business | 152 | 1218 | 619 | 604 | 9 | 2 | 4 (3 setup, 1 back without predecessor) | 582 | 17 |
| Pro | 201 | 1525 | 1345 | 1266 | 0 confirmed | 55 | 24 unresolved; also 7 component tests excluded | 173 | 0 |
| Control | 197 | 1841 | 525 | 524 | 0 confirmed | 0 | 1 | 1266 | 50 |

- "Links clicked" includes the back-without-predecessor and setup cases listed under "not clicked" in the last-but-one column.
- Back actions: Client 107 of 123 passed, Business 127 of 131, Pro 128 of 136, Control 2 of 2. The rest are in the totals above.
- Control: 3836 further instances of identical chrome (same sidebar item etc.) were skipped after two checks each.
- "Dead candidates not judged": the click landed on a scrim or another layer, so it says nothing about the element.
- Dead-control counts are name-based. They include table cells, column headers and possibly non-interactive cards or selected tabs. Treat them as a worklist, not as that many distinct defects.

### Review of failures
Every first-pass failure was re-run with a page reload and a taller viewport, then those needing scroll were re-run with the scroll offset measured from screenshots. A sample was checked by eye and by direct click (Client home, checkout, order hub; Business schedule and salon filters; Pro sheets, 320 and 200% frames; Control orders table). Not every screenshot was reviewed by eye.

Artefacts (not defects):
- Pro, 19: bottom tabs under an open modal sheet (expected).
- Pro, 19: whole-frame hotspot whose centre is covered by a child (the hotspot itself is listed as a defect in section 3).
- Pro, 17: "Ещё ..." scroll-to hints do not change the URL; the one sampled does scroll.
- Business, 2: salon filter sheet "Сбросить / Показать"; a direct click navigates.
- Retracted from earlier interim notes: content "covered by the sticky bar" (Client 81:11978, 108:242892; Business 81:31461, 81:31472, 82:48841) is reachable after scrolling and passes. The 200% text frames sampled (93:181647, 93:182463) do scroll.

## 2. Known reports: all confirmed
| Report | Evidence |
|---|---|
| Client categories and popular services open the faucet card | Category lists 113:60321 (Электрика, shows only "Замена розетки"), 113:60371, 113:60221, 113:60271 and popular cards 81:892, 81:902 lead to 81:10132 "Замена смесителя" (81:902 see C-4) |
| Registration proceeds without consent | 81:8161: checkbox 81:8205 does nothing, "Создать аккаунт" 81:8212 (looks disabled) goes to home 81:823 |
| Business different requests open Z-100042 | 81:14094 (14:00), 81:14103 (10:00), 81:3842 (розетка) go to 81:14381 |
| Business background tap goes to expired state | Sheet 81:4791 goes to 81:5848 "Время на решение истекло" |
| Pro urgent order switches to Z-100042 after "Выезжаю" | 81:7437 (shows Z-100052, 14:30) goes to 81:7553 (Z-100042, 14:00); same from 108:269790 |
| Control table rows dead | Example 81:20734: row 81:20905 does nothing. Most tables have at most one live row; 374 table cells and 223 rows clicked dead |

## 3. Real defects

### P0
- B-1 Business: background tap on the request sheet 81:4791 expires the request.
- B-2 Business: different requests open one order Z-100042 (nodes above).
- P-1 Pro: order identity changes Z-100052 to Z-100042 (81:7437, 108:269790; also after decline 108:271090 to 81:7374, tabs to 81:1923, route map 81:7298 / 81:7341 to 81:12992). Static text comparison found 29 taps Z-100052 to Z-100042 and 5 the other way (includes specimen whole-frame taps).
- P-2 Pro: whole-frame hotspots on size specimens: any background tap on 93:177322 accepts the order (to 93:177416); 93:177064 goes to "en route".
- C-1 Client: registration without consent.

### P1
- C-2 Client: wrong service card from categories and popular services.
- B-3 Business: rows below the fold cannot be reached, the frame does not scroll: 81:18784 (91:67100, 91:67110, 91:67123, 91:67146), 82:46560 (91:67728, 91:67738, 91:67751, 91:67764), 91:67441 (91:67583, same construction, not checked by eye). 9 links.
- B-4 Business: specialist choice: only row 81:4877 reacts (to 81:5642 "назначить не удалось"); other specialists do nothing.
- B-5 Business: wrong record after a tap: 81:14904 "Спор по заказу" Z-100042 opens a dispute for Z-100028 (also lands on a different frame than configured, 1 run); 81:32096 "Отправить" Z-100028 to Z-100009; 81:15201 cancel Z-100042 ends on Z-100036; 81:31616 row Z-100039 opens Z-100042.
- CT-1 Control: table rows and queue items dead (81:20734, 81:21911, 81:28070; queue items in 81:8250, 81:9192, 81:15790, 81:16122, 81:16394, 81:16621, 81:21309).
- CT-2 Control: wrong record: 81:28233 "№1066" on 81:28070 opens payment 87:77765 for №1062; "№1063 · Не пришёл" 81:16961 / 108:246850 opens 81:17009 (№1042); 81:6639 "Заказ №1064 отменён" opens 81:20734 where №1071 is selected.

### P2
- C-3 Client: payment row 91:64664 "Оплата после работы" on 81:12404 does nothing (direct click).
- C-4 Client: partly visible second popular card "Чистка кондиционера" does nothing (81:902 on 81:823, 81:45505 on 81:45491, 81:1007 on 81:939). Check horizontal scroll setup.
- C-5 Client: support tickets Z-100187 and Z-100160 (81:29978, 81:29989) both open Z-100214 (81:23196).
- C-6 Client dead: checkout and reschedule day chips (81:11895, 81:22766), checkboxes, toggle rows "Срочный заказ" / "Нужна закупка материалов".
- B-6 Business dead: calendar cells, toggles, checkboxes, 21 back arrows (e.g. 82:47745), День/Неделя/Месяц chips, day chips.
- CT-3 Control dead: column headers, filter chips (Статус, Период, Категория, Город, Компания), toggles.
- Back arrows on frames with no predecessor did nothing where checked (Client e.g. 81:37211, 81:38425).

### Language and theme after navigation
Static check of RU light flows: Client 0 and Business 0 links leave the variant. Pro has 7 links from KK specimen frames into RU frames (e.g. 93:179965 and 98:386476 to 98:386472; 93:180223 and 98:386514 to 93:180237). Control was not computed (the query failed). No theme switch was observed.

### Unresolved (not classified as defects)
Pro 24: mostly size specimens (320x568, 200% text, tablet) and component/overlay frames 93:177823, 93:177909, 93:181652, 93:182364, where the crawler's click did not reach the configured destination or could not set up. Client 1 setup (scrolled checkout frame). Business 3 setup (BZ-V3-065/066 schedule and company hours frames). Control 1: phone menu scrim 102:122342.

## 4. Per flow
Frames reachable = following configured links from the start. Flows share most frames, so rows overlap and must not be summed. "Not passed" includes artefacts and unresolved cases.

### Client

| Flow start | Node | Frames reachable | Links clicked | Passed | Not passed (all classes) |
|---|---|---|---|---|---|
| Order a home service (RU, light) | 81:823 | 84 | 369 | 359 | 10 |
| Guest sign-in before checkout | 81:7879 | 85 | 373 | 360 | 13 |
| First launch and sign-in | 81:7762 | 86 | 372 | 362 | 10 |
| System and server states | 91:77862 | 125 | 562 | 545 | 17 |

### Business

| Flow start | Node | Frames reachable | Links clicked | Passed | Not passed (all classes) |
|---|---|---|---|---|---|
| Вход и регистрация | 81:250 | 142 | 555 | 541 | 14 |
| Сегодня | 81:3843 | 141 | 554 | 540 | 14 |
| Заказы | 81:14147 | 141 | 554 | 540 | 14 |
| График | 81:18784 | 141 | 554 | 540 | 14 |
| Салон (Beauty, не активирован в Production) | 82:46025 | 141 | 554 | 540 | 14 |
| Уведомления | 81:4514 | 141 | 554 | 540 | 14 |
| Состояние: всё сделано | 82:57108 | 142 | 562 | 548 | 14 |
| Состояние: заказов нет | 82:57177 | 142 | 561 | 547 | 14 |
| Состояние: ошибка загрузки | 82:57495 | 143 | 570 | 556 | 14 |
| Состояние: нет соединения | 82:57564 | 143 | 570 | 556 | 14 |
| Состояние: офлайн | 82:57643 | 142 | 563 | 549 | 14 |
| Состояние: нет доступа | 82:57708 | 142 | 561 | 547 | 14 |
| Состояние: не привязан | 82:57777 | 143 | 565 | 551 | 14 |
| Состояние: конфликт | 82:57844 | 19 | 49 | 48 | 1 |
| Состояние: компания не открылась | 82:57885 | 143 | 564 | 550 | 14 |

### Pro

| Flow start | Node | Frames reachable | Links clicked | Passed | Not passed (all classes) |
|---|---|---|---|---|---|
| Pro V3 — job flow | 81:7118 | 91 | 540 | 515 | 25 |
| Pro V3 — urgent assignment | 81:7216 | 91 | 540 | 515 | 25 |
| Pro V3 — urgent assignment | 93:177322 | 109 | 651 | 605 | 46 |
| Pro V3 — urgent assignment | 93:178289 | 101 | 643 | 616 | 27 |
| Pro V3 — urgent assignment | 93:179256 | 101 | 643 | 614 | 29 |
| Pro V3 — urgent assignment | 93:181457 | 110 | 652 | 611 | 41 |
| Pro V3 — urgent assignment | 93:255067 | 101 | 673 | 645 | 28 |
| Pro V3 — main flow RU (sign in → payment) | 81:32662 | 92 | 541 | 516 | 25 |
| Pro V3 — Beauty | 81:38461 | 107 | 626 | 601 | 25 |
| Pro V3 — states tour | 81:6807 | 117 | 696 | 663 | 33 |
| Pro V3 specimen — 320x568 | 93:177064 | 109 | 651 | 605 | 46 |
| Pro V3 specimen — 360x800 | 93:178031 | 101 | 643 | 616 | 27 |
| Pro V3 specimen — 412x915 | 93:178998 | 101 | 643 | 614 | 29 |
| Pro V3 specimen — 200% text | 93:180934 | 110 | 652 | 611 | 41 |
| Pro V3 specimen — tablet 800x1280 | 93:254785 | 101 | 673 | 645 | 28 |

### Control

| Flow start | Node | Frames reachable | Links clicked | Passed | Not passed (all classes) |
|---|---|---|---|---|---|
| RU · Вход · компьютер | 81:6292 | 157 | 433 | 433 | 0 |
| RU · Вход · телефон | 81:6335 | 28 | 70 | 69 | 1 |
| RU · Решение спора | 81:8250 | 156 | 432 | 432 | 0 |
| RU · Красота · телефон | 87:48002 | 29 | 71 | 70 | 1 |
| RU · Нет доступа | 81:36108 | 157 | 433 | 433 | 0 |
| RU · Загрузка и ошибка | 81:36409 | 158 | 434 | 434 | 0 |
| RU · Рост и ИИ · pending #1064 | 91:75275 | 162 | 447 | 447 | 0 |
| RU · Комиссия · пример онлайн-режима | 91:65181 | 157 | 434 | 434 | 0 |

## 5. Not covered
- Dark, KK and EN copies, including their flow starting points; Control sections other than "RU · светлая" (responsive, etc.) unless reachable.
- Frames not reachable from a RU light flow start.
- Flows were not walked as end-to-end journeys: each frame was opened directly and each control clicked once. Back was tested from one predecessor.
- Semantic comparison was automated only for order numbers; service, client and address were compared by hand for the known reports only.
- No overlay actions, drag triggers or URL actions exist in the exported data, so none were tested. Scrolling was driven by mouse wheel; horizontal carousels were not swiped.
- Cases listed as "not clicked" and "unresolved" above; repeated Control chrome.

## 6. Rerun on other pages
Scripts are in /tmp/claude-0/s/150774398508/scratchpad/proto/. This is a session scratch folder and is not durable; copy it if it is needed later.
1. Export hotspots: run export.figma.js with use_figma (read-only; set the page id, the section or flow starts, and batch). The saved copy is the Control batch variant; large pages must be exported in batches and reassembled with assemble.py (merge_ctl.py for Control batches) into data/<page-id>.json.
2. Set the file and page ids in crawl.js if the V3.1 pages are in another file, then `./runall.sh 2` (crawl), `./verify.sh` (re-check failures), `./rescroll.sh` (measured-scroll re-check; overwrites earlier scroll results).
3. Summaries: `python3 -c "exec(open('fin.py').read()); print(summarize('81-229'))"`. CONFIRMED_CLIPPED in fin.py lists V3 frames judged by eye; reset it for new pages.
4. Failure screenshots are in fail/. Runtime for the four V3 pages is tens of minutes.
