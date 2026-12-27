# ZANGAR Pro: real DEV capture (2026-12-23)

Workflow run `dev-app-login-capture.yml` **51364256367** (role `pro`, APK run 51295945079 = main at the Identity warm-up, `verify_pro`): success.
Synthetic DEV fixture specialist, real sign-in through the Keycloak phone OTP (6 cells), real DEV backend data. The OTP field was never captured; the code is never printed or stored.
Images: `dev/pro-{home,orders,schedule,profile}[-dark].jpg` (540x1200 downscale of the 1080x2400 emulator frames).

## What this proves
- Native sign-in works on a device against DEV (first OTP request no longer times out after the warm-up, #863).
- The four tabs render with real data in light and dark: home (greeting, availability, today counters, nearest order empty state), orders (17 fixture orders, filter chips with counts, search), schedule (day mode, "no orders", read-only company schedule card, availability card), profile (green header with name, company, order count, status; grouped list).
- Earlier failures were: first OTP request timeout (fixed #863), capture script waiting for an EditText that the 6-cell form does not expose (#872), a removed schedule label (#875).

## What this does NOT prove
No side-by-side comparison with the owner references was done on these frames, so **no matrix status is raised** (none is DEV_VERIFIED). Only four landing tabs were captured; job details, lifecycle, estimates, photos, reviews and the rest of the 88 screens have no DEV capture yet. Only light/dark at one device size (Pixel 6 emulator, ru locale).

## Findings from the frames (to compare against references next)
1. Profile: the white "Профиль" title sat flush against the top edge of the green band. Fixed in code after this capture (top inset 2 -> 12 dp, header height unchanged; not re-captured on device). The company line is still truncated ("… · …").
2. Closed: refs 7/10 also show the page title under the logo bar, so it is not a deviation.
3. Home "today" counters are all 0 while the orders tab shows 17 completed fixture orders (all dated 9 Dec): consistent with "today", but DEV has no job for today, so the nearest-order card and the active states are not visible on DEV yet.

## Second capture (2026-12-24), run 51507850375 (APK run 51422123231)
Run **failed**: the emulator died during the reviews step, so there are light frames only and no dark or reviews frames. Signed in normally.
- `dev/pro-profile-fixed.jpg`: the profile title inset (#878) is confirmed on device.
- `dev/pro-job.jpg`: first job-details frame. Found: the order number was cut ("Заказ №Z-1000…"). Fixed in code (the status pill now wraps below; test `test/job_header_test.dart`), not re-captured.
- The bottom frame equals the top one (the content fits or the scroll did nothing); not verified further.
No reference comparison of the job screen was done in this note; no status raised.

## Third capture (2026-12-24), run 51513079186 (APK run 51511151186), successful
Frames: all four tabs light and dark, job details light (`dev/pro-job.jpg`, `dev/*-dark.jpg` replaced).
- Job details: the whole order number `Z-100023` is shown beside the status pill (the #892 fix confirmed on device).
- Dark theme: the four tabs rendered with no light surfaces seen.
- Reviews: the emulator died again at this step (second time, cause unknown: the log only shows the device gone), so there is no reviews frame and no dark job frame. The script now takes both job frames before trying reviews.
Not compared with the references here; no screen status raised.

## Fourth capture and reference comparison (2026-12-24), run 51638386686 (APK run 51636294619, main 801c3065)
Frames: four tabs and completed-job details, light and dark (`dev/`). The reviews step took the emulator down again (third time, cause unknown): no reviews frame.
The device is 411 dp wide; the headless comparisons used 512 dp, so they miss narrow-width layout changes.

| Screen (ref) | Found on device | Severity |
|---|---|---|
| Orders (16) | card stacked into one column, 2.5 orders visible instead of 4: fixed in code (two columns from 330 dp, `test/job_card_columns_test.dart`), not re-captured | major |
| Orders (16) | "История" chip partly off-screen (row scrolls), search placeholder truncated, extra refresh button | minor |
| Home (10) | same blocks and order; larger type relative to the mock, availability text wraps; no job today so the next-order card shows the empty state | minor |
| Day schedule (57) | company work-schedule card and availability banner are not on the reference; no break rows (no data); brand header instead of the green bar | major (extra blocks), rest recorded |
| Profile (66) | brand bar above the band, no photo or rating badge, no payouts row (out of MVP), extra rows push the logout row below the fold | minor |
| Job details | completed job has no matching reference; rendered without clipping in light and dark | - |

No screen is raised to DEV_VERIFIED by this run.

Re-capture, run 51644389488 (APK run 51642446318, after #918): the order card shows two columns on device, 3 whole cards and the start of a fourth. The "История" chip and search placeholder remain as recorded; the reviews step still takes the emulator down.

Schedule and profile re-capture, run 51665287215 (APK run 51663635983, main ed5df321): the day view ends at "Добавить доступное время" (#920 confirmed on device), light and dark; profile unchanged. The work-schedule screen opened by «Мой график» (#923) is not part of the capture script.
