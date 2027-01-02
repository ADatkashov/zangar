# ZANGAR Pro V3: final UX audit (2026-12-30)

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page "V3 — Pro" (81:237). Judged as a master on the road (one hand, dirty gloves) and against commercial field-service and driver apps. Only this Figma page was edited. No app code, no commits.

## Verdict

The daily job loop is now usable as one continuous flow on one order (#Z-100042): large slide actions for the status steps, Accept and Decline in the thumb zone, payment confirmation guarded by an explicit warning. It is competitive for the core loop. It is not yet ready to sign off as final: large-text and small-screen specimens lag behind the main screens, the design and the shipped app disagree on navigation, and nothing was tried on a device or in presentation mode.

## Method and limits

- Presentation mode cannot be run from this environment. Scenarios were walked by following the real prototype reactions from node to node and screenshotting the frames. Transitions, gestures (slide) and overlay motion are not verified.
- Tap counts exclude typing and camera shutter. A slide action counts as one action. They assume no errors.

## Scenarios and tap counts

| Scenario | Path | Actions |
|---|---|---|
| Sign in (6-digit OTP) | splash, Получить код, type code, Подтвердить, К заказам | 3 plus typing (4 clicks in the prototype) |
| Get assignment | offer card on Today; full details behind the card | 0 to see, 1 for details |
| Accept | Принять on Today (or card, then Принять заказ) | 1 (2 via details) |
| Decline | Отклонить, reason, Отказаться от заказа | 2 (3 if the default reason is changed) |
| Navigate | Выезжаю opens the location sheet, Открыть навигацию; or Маршрут, Открыть в навигаторе | 2 |
| Arrive, start | Я на месте, Начать работу | 1 each |
| Photos | Фото до и после, Снять, Открыть камеру, Отправить фото, Готово | 5 |
| Estimate | Цена и доп. работы, editor, Отправить клиенту | 2 plus line editing |
| Complete | Работа выполнена, Завершить заказ | 2 |
| Collect payment | Обновить статус (waits for the client), Подтвердить получение денег, Да, деньги получены | 2 once the client has acted, plus refreshes |
| Offer to money confirmed | full loop | 9 (11 with the two status refreshes) |
| Report a problem | job details, Возникла проблема, reason, Отправить | 2 from details (3 to 4 from Today) |
| Reschedule | job details, Перенести, Отправить запрос | 2 from details |
| Schedule | tab; Неделя or Месяц | 1 (2) |
| Income | tab | 1 |
| Profile, notifications | tab, bell | 1 |
| Support ticket | Профиль, Помощь и поддержка, Создать обращение, Отправить | 4 |

## Findings and fixes

### Blocker (fixed)
- The main flow changed order mid-way (#Z-100042 faucet became #Z-100052 pipe leak in finish and money screens, details showed urgent data). Unified on #Z-100042 14:00 across finish, money, details, decline text and specimens; 12 frames added (urgent details, main details before accept, main accepted, in 4 variants) and wiring corrected, including sign-in to Today.

### Major (fixed)
- Accept and Decline sat inside the offer card, high on the screen. Moved to a bottom action zone, 56 px, Accept takes the width.
- "Report a problem" did not match the app: free-text "what happened" plus a fake photo tile. Replaced with the app's 5 reasons and comment (min 5, max 500). The app has no photo attachment, so none is shown.
- Buttons with no action or missing ways back: submit on reschedule and problem, Готово on photos, Сохранить on stages and availability, photo capture tiles, add line, withdraw estimate.
- Empty income month had no way to another month. Month switcher added.
- "Дом и ремонт" domain selector showed on non-Beauty screens although the app shows it only to accounts that also hold the Beauty domain. Hidden outside Beauty.
- Month schedule listed one of three orders. All three rows now fit.

### Minor (fixed)
- Job cards that open details had no tap cue. Chevron added to the order number.
- Estimate row said "Согласовано 14 500 ₸" before any estimate was sent.
- KK and EN settings showed "Русский" as the selected language.
- 200% specimens: wrapped button, segment and day labels were left-aligned; the estimate title field clipped.

## Remaining

Major:
- Navigation mismatch: design has 4 tabs (Сегодня, Расписание, Доход, Профиль); the app (`apps/zangar_pro/lib/shell/pro_shell.dart`) has 5, including Orders. Needs a product decision before the Flutter port. Order history is reachable through Расписание, История и поиск.
- Size, 200% and tablet specimens are detached copies. Order data was aligned, but they do not have the new bottom Accept/Decline zone or the chevron. They cover RU and KK only.
- Beauty new appointment (81:38550) still has its actions inside the card.

Minor:
- Problem report and reschedule return to the previous screen with no "sent" confirmation.
- The urgent path merges into #Z-100042 data after Выезжаю.
- Completed-history rows for other services open the faucet and pipe report.
- The estimate on the faucet order is titled "Замена участка трубы"; a master may read it as the wrong order.
- Availability sheet opened from Today sits over the Schedule screen.
- "О приложении" leads to Settings. The company row and Push row only go back.
- At 360x800 the third client photo is cut at the edge of the urgent offer (no scroll cue).
- At 200% the segmented control stacks into three rows and pushes the orders down.

Recommendations (not added because the app does not have them):
- Quick-reply chips in chat ("Буду через 10 минут") for gloved hands.
- Photo attachment on problem reports.

## Script checks, rerun after the last edit

- 563 frames, 32 flow starting points, all frames reachable from them, no frame without an action.
- 3094 click targets, none under 48x48 (scroll hints excluded). 0 broken destinations; 24 in-frame scroll-hint targets in specimens.
- 8261 text/background pairs (solid backgrounds only): 12 below the contrast threshold, on disabled-state button labels.
- No placeholder strings (Lorem, TODO, default labels) found; no new visual placeholders seen in screenshots.
- 27 specimen frames (320x568 and 200%) have content below the viewport. This is intended scrolling with a scroll hint.

## Unverified

- Presentation mode, device behaviour, one-handed reach on real hardware, sunlight legibility.
- RU/KK/EN wording by native speakers.
- Not every Dark/KK/EN frame was re-viewed at readable size after the edits; sampled sections were.
- Dark map: the map component is light only; the route screen uses an override.
- EN and Dark at 320/360/412, 200% and tablet (no specimens exist).
- Rights for the AI-generated imagery (see `imagery.md`).
- `screens-pro.md` is stale relative to this page.
- The logo is not approved; current marks are kept.

## Prototype starting points (RU light)

| Flow | Node | URL |
|---|---|---|
| Main: sign in to payment | 81:32662 | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81%3A237&node-id=81-32662&starting-point-node-id=81%3A32662 |
| Job flow from a new assignment | 81:7118 | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81%3A237&node-id=81-7118&starting-point-node-id=81%3A7118 |
| Urgent assignment | 81:7216 | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81%3A237&node-id=81-7216&starting-point-node-id=81%3A7216 |
| Beauty (not active in Production) | 81:38461 | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81%3A237&node-id=81-38461&starting-point-node-id=81%3A38461 |
| States tour | 81:6807 | https://www.figma.com/proto/7kPoFF8gwuCOJSOe2rkZzU/?page-id=81%3A237&node-id=81-6807&starting-point-node-id=81%3A6807 |

Variant starting points (same flows): Dark 91:107010, 91:102017, 91:102048; KK 91:116894, 91:113157, 91:113253; EN 91:125678, 91:121637, 91:121741.
