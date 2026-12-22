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
