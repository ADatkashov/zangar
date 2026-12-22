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
