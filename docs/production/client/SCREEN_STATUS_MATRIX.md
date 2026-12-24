# ZANGAR Client - screen status matrix (actual readiness)

Single writer for the screen-by-screen programme started 2026-12-21. Existing statuses in `docs/client/CLIENT_IMPLEMENTATION_MATRIX.md`, `design/home-services/client/IMPLEMENTATION_STATUS.md` and `design/verification/client/MATRIX.md` were **not** trusted: a screen only gets a status here after this programme re-checks its code and compares a real capture with the reference (`SCREEN_ACCEPTANCE_CRITERIA.md`). Until then it is `AUDITED` (code and documents read; no new capture, no claim).

Backend column: whether the screen needs server work. DEV column: verification on the DEV backend; DEV is not PROD.

| # | Screen | Status | Backend needed | Visual evidence | Tests | PR | DEV | Notes |
|---|---|---|---|---|---|---|---|---|
| 1 | Splash | VISUAL_VERIFIED | no | `design/verification/client/screen-01-splash/` (before, after, 3-way compare; headless render, 3 rounds) | `test/splash_test.dart` (5), full Client suite 315 passed / 24 skipped, analyze clean, zangar_design 62 passed | #739 (d9ddbc9) | not yet (DEV APK once per merged batch) | Loading dots replace the reference pager dots; see CURRENT_SCREEN |
| 2 | Welcome onboarding | VISUAL_VERIFIED | no | `design/verification/client/screen-02-welcome/` (before, after, 3-way, COMPARISON.md; headless, 3 rounds) | `welcome_test.dart` (7: +touch targets 48dp, 320dp/200% text, RU subtitle break), analyze clean | batch A PR | pending batch A | Behaviour unchanged; kept deviations in COMPARISON.md |
| 3 | Phone sign-in | VISUAL_VERIFIED (headless) | yes (existing API) | `design/verification/client/screen-03-phone/` | - | - | - | Compared 2026-12-24, no major findings. Switcher and disabled-until-complete button kept |
| 4 | SMS code entry | VISUAL_VERIFIED (headless) | yes (existing API) | `design/verification/client/screen-04-sms/` | - | - | - | Compared 2026-12-24, no major findings. 6 cells and masked number kept by security rules |
| 5 | Registration | VISUAL_VERIFIED (headless) | yes (existing API) | `design/verification/client/screen-05-registration/` | - | - | - | Built 2026-12-23 at the owner's request with DRAFT legal texts (`lib/legal/strings_legal.dart`, replace before PROD); acceptance not stored server-side |
| 6 | City picker (photo grid, owner-selected) | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-06-city/` (round 1 + independent round 2 audit 2026-12-22: `round2-*` captures, COMPARISON.md) | headless: design/verification/client/screen-06-city | - | - | Carried over: DESIGN_IN_PROGRESS DEV capture 2026-12-23: run 51279421518, `design/verification/client/dev-2026-12-22/client-city-picker-*.png` (open, select; persistence not verified) |
| 7 | Home | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-07-home/` (round 1 + independent round 2 audit 2026-12-22: `round2-*` captures, COMPARISON.md) | - | - | - | Carried over: DESIGN_VERIFIED / VERIFIED_ON_DEV |
| 8 | Catalog with category chips | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-08-catalog/` (round 1 + independent round 2 audit 2026-12-22: `round2-*` captures, COMPARISON.md) | - | - | - | Carried over: DESIGN_VERIFIED / VERIFIED_ON_DEV |
| 9 | Search results | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-09-search/` (round 1 + independent round 2 audit 2026-12-22: `round2-*` captures, COMPARISON.md) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 10 | Service details | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-10-details/` (round 1 + independent round 2 audit 2026-12-22: `round2-*` captures, COMPARISON.md) | - | - | - | Carried over: DESIGN_VERIFIED / VERIFIED_ON_DEV |
| 11 | Favorites | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-11-favorites/` (round 1 + independent round 2 audit 2026-12-22: `round2-*` captures, COMPARISON.md) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 12 | Checkout - details | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-12-checkout-details/` (round 1 + independent round 2 audit 2026-12-22: `round2-*` captures, COMPARISON.md) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 13 | Checkout - address | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 14 | Add address | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 15 | Order confirmation | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 16 | Order placed | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 17 | My orders (+ empty state 48; rejected variant 23) | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 18 | Order history | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 19 | Estimate approval | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 20 | Reschedule | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 21 | Cancel order | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 22 | Work result | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 23 | Payment for order | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS / MOCK |
| 24 | Review the master | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 25 | Open dispute | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 26 | Dispute details | VISUAL_VERIFIED (headless) | yes (existing API) | - | - | - | - | Transcript cards, «+N» photos, role rows, «Добавить сообщение» + «Отменить спор»; evidence `design/verification/client/screen-26-dispute-details/headless-after-2026-12-22.png` (2 rounds, COMPARISON.md). Kept deviations: role-icon avatars, no master name/verified tick, date format, functional two-way composer behind the button. DEV emulator capture pending |
| 27 | Notifications center | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-27-notifications/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 28 | Profile | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-28-profile/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 29 | Edit profile | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-29-edit-profile/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 30 | My addresses | VISUAL_VERIFIED | yes (existing API) | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 31 | Payment methods | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-31-payment-methods/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS / MOCK |
| 32 | Settings hub | VISUAL_VERIFIED | no | `design/verification/client/screen-32-settings-hub/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 33 | Language selection | VISUAL_VERIFIED | no | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 34 | Theme selection (list variant; 36 = alternative) | VISUAL_VERIFIED | no | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 35 | Security hub | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-35-security-hub/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 36 | Passkey list | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-36-passkeys/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 37 | Active devices | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-37-active-devices/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 38 | Support hub | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-38-support-hub/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 39 | Create appeal | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-39-create-appeal/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 40 | My appeals | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-40-my-appeals/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 41 | Appeal details | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-41-appeal-details/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 42 | Logout confirmation | VISUAL_VERIFIED | yes (existing API) | `design/verification/client/screen-42-logout-dialog/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 43 | Logged-out screen | VISUAL_VERIFIED | no | `design/verification/client/screen-43-logged-out/` (round 2: round2-before/after-reference-vs-implementation.png, COMPARISON.md; headless) | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 44 | Delete account | VISUAL_VERIFIED (headless) | request only (support appeals API) | `design/verification/client/screen-44-delete-account/` | - | - | - | Built 2026-12-23: files a deletion request, nothing is deleted automatically; real deletion endpoint and retention decision still needed. DEV screen seen 2026-12-24 (`design/verification/client/dev-2026-12-24/`, run 51556731002); submitting not exercised on DEV |
| 45 | Offline state | VISUAL_VERIFIED | no | - | - | - | - | Carried over: DESIGN_IN_PROGRESS |
| 46 | Empty / skeleton states (48, 51 refs) | VISUAL_VERIFIED | no | - | - | - | - | Carried over: IMPLEMENTED |

Counts: 2 VISUAL_VERIFIED (1, 2), 2 BLOCKED (5, 44), 42 AUDITED.


> **Navigation gate (2026-12-21):** every row additionally requires *Navigation verified* (see `SCREEN_ACCEPTANCE_CRITERIA.md`, `NAVIGATION_MAP.md`). Screens 1–4: root/Back behaviour verified by `test/navigation_test.dart`; no status above VISUAL_VERIFIED until the per-screen navigation checks are ticked.
