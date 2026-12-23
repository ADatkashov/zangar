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
1. Profile: the white "Профиль" title sits flush against the top edge of the green band right under the app bar (cramped); the company line is truncated ("… · …").
2. Home and schedule show a page title under the app bar ("Главная", "Расписание на день") in addition to the logo bar; confirm against refs 7 and 56 whether the reference has both.
3. Home "today" counters are all 0 while the orders tab shows 17 completed fixture orders (all dated 9 Dec): consistent with "today", but DEV has no job for today, so the nearest-order card and the active states are not visible on DEV yet.
