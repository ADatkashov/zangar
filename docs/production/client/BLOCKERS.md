# Blockers (real, external)

| Screen(s) | Blocker | Needed from the owner | Source |
|---|---|---|---|
| 5 Registration (before PROD) | Screen built with agent-written DRAFT agreement and privacy texts; no server record of acceptance | Owner replaces texts in `lib/legal/strings_legal.dart` and approves; acceptance endpoint | matrix AUTH-05 |
| 44 Delete account (before PROD) | Screen files a deletion request through support; an operator must act on it manually. No deletion endpoint; retention is a legal/product decision | Retention decision, then deletion endpoint | matrix SEC-05 |
| Auth (3-4), all signed-in screens on PROD | Real SMS provider and legal approvals; DEV uses the fake provider | Provider contract, approvals | `design/home-services/client/IMPLEMENTATION_STATUS.md` mock inventory |
| 23, 31 Payments | Real PSP (DEV/TEST mock only) | Owner-approved PSP | `docs/client/PAYMENTS.md` |
| 13, 14 Maps | Production hosting for tiles and geo search | Hosting decision | mock inventory |
| 7-10 Photography | Licensed photography (DEV images are crops of the references) | Licensed assets | mock inventory |
| Release | `main` protection ruleset not imported; Maven Central 429s for GitHub runners; DEV push/photo-upload checks | Owner actions 1, 2, 5 in `NEXT_TASK.md` | `NEXT_TASK.md` |
| Screen 1 | None | - | - |

Not blockers: Flutter was not installed in this sandbox and was installed from the official release archive (FLUTTER_VERSION 3.50.1 from the CI workflow); local Gradle/JVM checks are not needed for screen 1.
| DEV orders/review capture | `--verify-orders` (run 51059785107) renders the real Orders tabs but cannot finish: the script expects fixture text «Тестовая отмена» and an unreviewed completed order, and the re-seed workflow `home-services-dev-orders-fixtures` (run 51060849982) fails its own assertion `orders tabs mismatch` (active >= 4 expected, DEV has 2). | Needs a look at DEV seed state / `services/home-services/ops/dev_orders_fixtures.py` (not Client UI). Orders screens stay VISUAL_VERIFIED headless; partial DEV evidence in `design/verification/client/dev-2026-12-22/`. |
