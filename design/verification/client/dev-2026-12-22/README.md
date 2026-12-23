# Client DEV verification, 2026-12-22

Existing workflow `dev-app-login-capture.yml` (role client, `--verify-new-screens`), run 51000752763, APK from Client app run 50993998426 (main 3473cf1). Real DEV fixture account; Android emulator; light theme; signed in through the existing OTP mechanism (the code is never printed or stored).

| File | Screen | Result |
|---|---|---|
| client-search-services.png | 31 Search, Services tab | real seeded services («Установка смесителя», «Ремонт смесителя»), «Найдено 2 услуги» |
| client-search-masters.png | 31 Search, Masters | 3 real masters |
| client-search-companies.png | 31 Search, Companies | 2 real companies |
| client-favorites-screen.png | 20 Favorites | honest empty state (the DEV fixture has no favorites) |
| client-security.png | 35 Security hub | hub with sign-in, Passkey, devices |
| client-dispute-thread.png | 26 Dispute details | real resolved dispute with thread; closed composer note shown |

Not verified on DEV in this pass: `--verify-details`, `--verify-favorites` (both target the old Home popular-services hearts, removed by the Batch B Home redesign; the script needs reworking onto catalog/search hearts), catalog, orders, checkout, city. Keycloak allows 5 SMS per phone per hour, so these are run in separate later batches.

## Second pass (2026-12-22 10:22-10:30 UTC)
APK run 51007859668 (main 8163070, includes the favourite heart semantics), script from main 9a29aa8.
- `--verify-favorites`, run 51032529824: PASSED. A real DEV favorite toggle and its restoration both persisted after an app restart (the notification permission is pre-granted via adb so the relaunch prompt cannot cover the UI).
- `--verify-details`, run 51033869157: PASSED. `client-details*.png` (light/dark, top and scrolled): real seeded service «Установка смесителя» with gallery 1/3, price from 6 000 ₸, included works, recommended master Алмат С., «Заказать услугу».

## Catalog pass (run 51041876890, 11:07-11:15 UTC) — PARTIAL
`--verify-catalog` rendered and captured the real DEV catalog (`client-catalog-all/-1-plumbing/-6-furniture/-search.png` here; all six categories and the search are in the run artifact): category list with photos, «Услуги в категории «Сантехника» (5)», furniture (3), search «faucet» → «Найдено (2)». The run then failed (script, not app) at the «Сантехника» chip after clearing the search, before the details/back/dark steps. The script now waits for the chips and refreshes the chip row height after clearing the search, and saves `client-chip-<name>.png` on a chip timeout; re-run pending.

## Catalog pass — PASSED (run 51048983997, 11:47-11:50 UTC)
`--verify-catalog` passed end to end on DEV: category list, all six categories, search «faucet» → «Найдено (2)», service details with gallery from the catalog, Back keeps the category («Услуги в категории «Сантехника» (5)»), and dark mode (plumbing, electrical). The earlier partial pass (3 failed runs) was the capture script (a stray Back keypress), not the app; the `client-catalog-*.png` files here supersede it.
**Finding (minor, UX):** after Back from the service details the search field regains focus and the keyboard reopens (visible in `client-catalog-back-kept-category.png` and the dark shots). In this capture the field had been left focused by clearing the search; a real user doing the same gets the same keyboard-on-return. Candidate fix: unfocus the search field before pushing details/when picking a category. `catalog_tab.dart` is at its size cap (782 lines), so the fix needs a small extraction first.

## Keyboard-on-return fix verified on DEV (run 51057625183, APK run 51054726059 = main 1e426a1, 12:30-12:35 UTC)
`--verify-catalog` passed again with the fix from #807. `client-catalog-back-kept-category-after-fix.png` / `client-catalog-dark-1-plumbing-after-fix.png`: after Back from the service details the category list is kept and the keyboard stays closed (compare `client-catalog-back-kept-category.png`, before the fix).

## Orders pass — PARTIAL (run 51059785107, 12:43-12:45 UTC; fixtures run 51060849982)
`--verify-orders` rendered the real DEV Orders tab: `client-orders-active-light.png` (Активные 2: order Z-100043 «Мастер назначен», Z-100002 «Подтверждён», progress steps, «Нужна помощь?»), `client-orders-completed-light.png` (Выполнен cards, completion date, total cost 4 000 ₸, «Ваша оценка» with «Отзыв на проверке»), `client-orders-cancelled-tab.png` (cancelled cards with «Не принят исполнителем» and the automatic decline reason). The app is fine. The script then timed out waiting for the fixture-specific cancel reason «Тестовая отмена», which is not on the list, and every visible completed order is already reviewed, so the review-screen steps have no unreviewed order to open.
The re-seed (`home-services-dev-orders-fixtures`, run 51060849982) seeded and then failed its own last assertion `orders tabs mismatch` (it expects active >= 4, completed >= 2, cancelled >= 1 for the fixture client; DEV shows Активные 2). Not debugged further: it needs DEV service state or the shared ops script, outside this session's scope. Follow-up recorded in BLOCKERS.

## Checkout pass — PARTIAL (run 51062239959, 12:55-12:58 UTC; first attempt 51061451302 lost its emulator mid-run, infrastructure)
`--verify-checkout` drove the real DEV flow through service → details (date/time, description «E2E_checkout_check», photo block, estimated cost) → address (typed «Abaya_1», map tiles from OpenStreetMap, floor/entrance fields, save-address toggle; RU/KK/EN/dark variants in the run artifact) → the confirmation step `client-checkout-3-confirm.png` («Подтверждение заказа», address, date/time, task description, estimated cost 6 000 ₸ with the «Выбранное время — пожелание…» note, «Отправить заказ»). The script then timed out only because it still looked for the old CTA label «Подтвердить заказ»; fixed to accept «Отправить заказ». The order-placement, tracking and restart steps are not yet verified on DEV (re-run pending after merge; it places one synthetic DEV order).

## Checkout re-run (run 51070365361, 13:35-13:40 UTC) — draft restored, script made idempotent
The app restored the unfinished checkout draft from the earlier partial run on a fresh emulator session (`client-checkout-1-details-restored-draft.png`: «Завтра, 23 дек.», 09:00 – 10:00, description «E2E_checkout_check», «Срочный заказ» on), so the script's «Выберите дату» field no longer existed and it timed out. That is the app behaving well (a draft survives re-entry); the script now keeps a restored draft (details and address steps) instead of retyping it. The order placement, tracking and restart steps are still unverified on DEV; one more run after this merges.

## Checkout attempts 3 and 4 (13:54 and 14:10 UTC) — runner instability, not the app
- Run 51074403397: the emulator disappeared from adb after the SMS challenge (`device 'emulator-5554' not found`) before any checkout step.
- Run 51077787589: the service-details request failed on the emulator, so the app showed its designed error state «Не удалось загрузить услугу» with «Повторить» (`client-service-details-load-error-runner.png`; a useful real-device check that the error/retry state renders) and the script timed out waiting for the checkout form.
Both are transient runner/network failures. Not retried further to stay inside the 5 SMS/hour limit; order placement, tracking and restart remain unverified on DEV.

## Checkout pass 5 (run 51147024398, 19:22-19:25 UTC) — order placed on DEV, tracking/restart not reached
With the notification permission pre-granted (#819) the run completed details → address → confirmation (RU/KK/EN/dark variants) → **order placed**: `client-checkout-4-placed.png` shows «Заказ оформлен!», the server number №Z-100068, the service card (photo, 6 000 ₸, 23 декабря · 09:00–10:00, Abaya_1) and the «Что дальше?» timeline with «Отслеживать заказ» / «На главную». Confirmation: `client-checkout-3-confirm.png` and `-dark`. The emulator then disappeared from adb ~40 s later, during the tracking step, so «track → Home → restart → listed once» is still unverified (runner instability; the order Z-100068 is a synthetic DEV order created by this run).

## City picker on DEV (run 51279421518, 2026-12-23 07:47 UTC, APK run 51054726059)
Signed in as the synthetic DEV client, the capture reached Home → city picker: «Ваш текущий город» card with Алматы, the six popular cities from the real catalog, search field, «Продолжить» and «Выбрать позже». Tapping Астана moves the selection ring (`client-city-picker-switched.png`); light and dark captured (`client-city-picker-light.png`, `-dark.png`). The OTP field is not visible in any of them. Not verified here: that the switched city persists across restart and changes Home content (needs a second run).
