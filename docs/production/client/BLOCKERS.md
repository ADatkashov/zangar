# Blockers (real, external)

| Screen(s) | Blocker | Needed from the owner | Source |
|---|---|---|---|
| 5 Registration | Agreement/terms/privacy texts and URLs are owner-supplied legal content | Legal texts or URLs | matrix AUTH-05 |
| 44 Delete account | No deletion endpoint; retention of order history, reviews, disputes and the Identity user is a legal/product decision | Retention decision | matrix SEC-05 |
| Auth (3-4), all signed-in screens on PROD | Real SMS provider and legal approvals; DEV uses the fake provider | Provider contract, approvals | `design/home-services/client/IMPLEMENTATION_STATUS.md` mock inventory |
| 23, 31 Payments | Real PSP (DEV/TEST mock only) | Owner-approved PSP | `docs/client/PAYMENTS.md` |
| 13, 14 Maps | Production hosting for tiles and geo search | Hosting decision | mock inventory |
| 7-10 Photography | Licensed photography (DEV images are crops of the references) | Licensed assets | mock inventory |
| Release | `main` protection ruleset not imported; Maven Central 429s for GitHub runners; DEV push/photo-upload checks | Owner actions 1, 2, 5 in `NEXT_TASK.md` | `NEXT_TASK.md` |
| DEV captures | `dev-login-capture.py --verify-favorites/--verify-details` drive the removed Home popular-services hearts; the favourite hearts on catalog/search cards expose no checked state (a11y gap) | Not an owner item: script reworked onto the catalog hearts and hearts now expose checked state (PR pending); DEV re-run pending | run 51001535496 |
| Screen 1 | None | - | - |

Not blockers: Flutter was not installed in this sandbox and was installed from the official release archive (FLUTTER_VERSION 3.50.1 from the CI workflow); local Gradle/JVM checks are not needed for screen 1.
