# ZANGAR Business pixel-perfect design audit matrix

Reference set: 69 JPEG files in `design/home-services/business/` (800x1600 px = 400x800 dp @2x); README indexes 68, plus `11.19.30 (1)` duplicates etc. are resolved by name below. Source of truth = JPEGs only. Capture harness: `apps/zangar_business/test/support/shot.dart` + `test/design_capture_test.dart` (env-gated), compare: `scripts/design_compare.py`.

Status legend: DESIGN_LOCAL_VERIFIED = headless harness compared against the JPEG (not device); NOT_AUDITED = no design capture/comparison done yet (functional status from `docs/business/BUSINESS_IMPLEMENTATION_MATRIX.md` does NOT imply design match).

| ref | original JPEG | screen | visual status | found diffs | fixes | evidence | accepted deviations | SHA |
|---|---|---|---|---|---|---|---|---|
| 01 | `WhatsApp Image 2026-12-12 at 11.19.30.jpeg` | Splash (dark, briefcase) (`shell/splash.dart`) | DESIGN_LOCAL_VERIFIED | no four-petal clover mark (had Z mark), no wave bands, briefcase asset magenta and oversized, gradient too dark, tagline too bold | clover CustomPainter (top-right petal tint), `_SplashWavesPainter`, briefcase recolored to violet + resized, gradient re-sampled from JPEG, keys splash-mark/briefcase/tagline/waves | `design/verification/business/ref01_splash_cmp.jpg` | pager dots omitted (no real carousel; owner decision); status bar/home indicator are OS chrome; glass-pedestal briefcase artwork not identical (asset) | this PR |
| 02 | `WhatsApp Image 2026-12-12 at 11.19.30 (1).jpeg` | Business sign-in (phone + Passkey) | NOT_AUDITED | - | - | - | - | - |
| 03 | `WhatsApp Image 2026-12-12 at 11.19.30 (2).jpeg` | Confirm number (SMS code; 4 boxes in mock, real OTP is 6 digits) | NOT_AUDITED | - | - | - | - | - |
| 04 | `WhatsApp Image 2026-12-12 at 11.19.31.jpeg` | Representative registration | NOT_AUDITED | - | - | - | - | - |
| 05 | `WhatsApp Image 2026-12-12 at 11.19.31 (1).jpeg` | Company registration (ТОО/ИП, БИН) | NOT_AUDITED | - | - | - | - | - |
| 06 | `WhatsApp Image 2026-12-12 at 11.19.31 (2).jpeg` | Company information (logo, contacts, address) | NOT_AUDITED | - | - | - | - | - |
| 07 | `WhatsApp Image 2026-12-12 at 11.19.31 (3).jpeg` | Data verification summary | NOT_AUDITED | - | - | - | - | - |
| 08 | `WhatsApp Image 2026-12-12 at 11.19.31 (4).jpeg` | Application submitted (status timeline) | NOT_AUDITED | - | - | - | - | - |
| 09 | `WhatsApp Image 2026-12-12 at 11.19.32.jpeg` | Application rejected (correction list) | NOT_AUDITED | - | - | - | - | - |
| 10 | `WhatsApp Image 2026-12-12 at 11.19.32 (1).jpeg` | Company connected (success) | NOT_AUDITED | - | - | - | - | - |
| 11 | `WhatsApp Image 2026-12-12 at 11.19.32 (2).jpeg` | Home dashboard — variant A | NOT_AUDITED | - | - | - | - | - |
| 12 | `WhatsApp Image 2026-12-12 at 11.19.32 (3).jpeg` | Home dashboard — variant B | NOT_AUDITED | - | - | - | - | - |
| 13 | `WhatsApp Image 2026-12-12 at 11.19.33.jpeg` | Home dashboard — variant C | NOT_AUDITED | - | - | - | - | - |
| 14 | `WhatsApp Image 2026-12-12 at 11.19.33 (1).jpeg` | Today summary (KPIs, needs attention) | NOT_AUDITED | - | - | - | - | - |
| 15 | `WhatsApp Image 2026-12-12 at 11.19.33 (2).jpeg` | Notifications | NOT_AUDITED | - | - | - | - | - |
| 16 | `WhatsApp Image 2026-12-12 at 11.19.33 (3).jpeg` | Orders list | NOT_AUDITED | - | - | - | - | - |
| 17 | `WhatsApp Image 2026-12-12 at 11.19.33 (4).jpeg` | New order incoming (accept/decline, timer) | NOT_AUDITED | - | - | - | - | - |
| 18 | `WhatsApp Image 2026-12-12 at 11.19.34.jpeg` | Order detail (incoming) | NOT_AUDITED | - | - | - | - | - |
| 19 | `WhatsApp Image 2026-12-12 at 11.19.34 (1).jpeg` | Accept order confirmation | NOT_AUDITED | - | - | - | - | - |
| 20 | `WhatsApp Image 2026-12-12 at 11.19.34 (2).jpeg` | Order accepted (diptych export) | NOT_AUDITED | - | - | - | - | - |
| 21 | `WhatsApp Image 2026-12-12 at 11.19.34 (3).jpeg` | Assign master | NOT_AUDITED | - | - | - | - | - |
| 22 | `WhatsApp Image 2026-12-12 at 11.19.34 (4).jpeg` | Replace master | NOT_AUDITED | - | - | - | - | - |
| 23 | `WhatsApp Image 2026-12-12 at 11.19.35.jpeg` | Decline order (reasons) | NOT_AUDITED | - | - | - | - | - |
| 24 | `WhatsApp Image 2026-12-12 at 11.19.35 (1).jpeg` | Order execution progress | NOT_AUDITED | - | - | - | - | - |
| 25 | `WhatsApp Image 2026-12-12 at 11.19.35 (2).jpeg` | Estimate for order (approval status) | NOT_AUDITED | - | - | - | - | - |
| 26 | `WhatsApp Image 2026-12-12 at 11.19.35 (3).jpeg` | Reschedule date/time (business-initiated) | NOT_AUDITED | - | - | - | - | - |
| 27 | `WhatsApp Image 2026-12-12 at 11.19.35 (4).jpeg` | Photo report (before/after) | NOT_AUDITED | - | - | - | - | - |
| 28 | `WhatsApp Image 2026-12-12 at 11.19.36.jpeg` | Complete order (confirmation checklist) | NOT_AUDITED | - | - | - | - | - |
| 29 | `WhatsApp Image 2026-12-12 at 11.19.36 (1).jpeg` | Order history (chronology) | NOT_AUDITED | - | - | - | - | - |
| 30 | `WhatsApp Image 2026-12-12 at 11.19.36 (2).jpeg` | Cancelled order (reason, initiator) | NOT_AUDITED | - | - | - | - | - |
| 31 | `WhatsApp Image 2026-12-12 at 11.19.36 (3).jpeg` | Disputes list | NOT_AUDITED | - | - | - | - | - |
| 32 | `WhatsApp Image 2026-12-12 at 11.19.36 (4).jpeg` | Dispute detail (positions of parties) | NOT_AUDITED | - | - | - | - | - |
| 33 | `WhatsApp Image 2026-12-12 at 11.19.37.jpeg` | My services list | NOT_AUDITED | - | - | - | - | - |
| 34 | `WhatsApp Image 2026-12-12 at 11.19.37 (1).jpeg` | Add service — step 1: category | NOT_AUDITED | - | - | - | - | - |
| 35 | `WhatsApp Image 2026-12-12 at 11.19.37 (2).jpeg` | Add service — step 2: main info | NOT_AUDITED | - | - | - | - | - |
| 36 | `WhatsApp Image 2026-12-12 at 11.19.37 (3).jpeg` | Add service — step 3: price & options | NOT_AUDITED | - | - | - | - | - |
| 37 | `WhatsApp Image 2026-12-12 at 11.19.37 (4).jpeg` | Add service — step 4: photos | NOT_AUDITED | - | - | - | - | - |
| 38 | `WhatsApp Image 2026-12-12 at 11.19.38.jpeg` | Add service — step 5: review & publish | NOT_AUDITED | - | - | - | - | - |
| 39 | `WhatsApp Image 2026-12-12 at 11.19.38 (1).jpeg` | Service published (success) | NOT_AUDITED | - | - | - | - | - |
| 40 | `WhatsApp Image 2026-12-12 at 11.19.38 (2).jpeg` | Service details | NOT_AUDITED | - | - | - | - | - |
| 41 | `WhatsApp Image 2026-12-12 at 11.19.38 (3).jpeg` | Service statistics | NOT_AUDITED | - | - | - | - | - |
| 42 | `WhatsApp Image 2026-12-12 at 11.19.38 (4).jpeg` | Edit service | NOT_AUDITED | - | - | - | - | - |
| 43 | `WhatsApp Image 2026-12-12 at 11.19.39.jpeg` | Service status (activate/deactivate) | NOT_AUDITED | - | - | - | - | - |
| 44 | `WhatsApp Image 2026-12-12 at 11.19.39 (1).jpeg` | Deactivate service confirmation | NOT_AUDITED | - | - | - | - | - |
| 45 | `WhatsApp Image 2026-12-12 at 11.19.39 (2).jpeg` | Categories list | NOT_AUDITED | - | - | - | - | - |
| 46 | `WhatsApp Image 2026-12-12 at 11.19.39 (3).jpeg` | Services in category | NOT_AUDITED | - | - | - | - | - |
| 47 | `WhatsApp Image 2026-12-12 at 11.19.39 (4).jpeg` | Team (employees list) | NOT_AUDITED | - | - | - | - | - |
| 48 | `WhatsApp Image 2026-12-12 at 11.19.40.jpeg` | Add employee | NOT_AUDITED | - | - | - | - | - |
| 49 | `WhatsApp Image 2026-12-12 at 11.19.40 (1).jpeg` | Employee profile | NOT_AUDITED | - | - | - | - | - |
| 50 | `WhatsApp Image 2026-12-12 at 11.19.40 (2).jpeg` | Edit employee profile | NOT_AUDITED | - | - | - | - | - |
| 51 | `WhatsApp Image 2026-12-12 at 11.19.40 (3).jpeg` | Employee work schedule (weekly) | NOT_AUDITED | - | - | - | - | - |
| 52 | `WhatsApp Image 2026-12-12 at 11.19.40 (4).jpeg` | Team statistics | NOT_AUDITED | - | - | - | - | - |
| 53 | `WhatsApp Image 2026-12-12 at 11.19.41.jpeg` | Employee activity calendar | NOT_AUDITED | - | - | - | - | - |
| 54 | `WhatsApp Image 2026-12-12 at 11.19.41 (1).jpeg` | Employee orders | NOT_AUDITED | - | - | - | - | - |
| 55 | `WhatsApp Image 2026-12-12 at 11.19.41 (2).jpeg` | Employee reviews (rating breakdown) | NOT_AUDITED | - | - | - | - | - |
| 56 | `WhatsApp Image 2026-12-12 at 11.19.41 (3).jpeg` | Employee actions + deactivate sheet | NOT_AUDITED | - | - | - | - | - |
| 57 | `WhatsApp Image 2026-12-12 at 11.19.41 (4).jpeg` | Consumer catalog — Plumbing (cross-app view) | NOT_AUDITED | - | - | - | - | - |
| 58 | `WhatsApp Image 2026-12-12 at 11.19.43.jpeg` | Consumer catalog — Climate | NOT_AUDITED | - | - | - | - | - |
| 59 | `WhatsApp Image 2026-12-12 at 11.19.43 (1).jpeg` | Consumer catalog — Furniture assembly | NOT_AUDITED | - | - | - | - | - |
| 60 | `WhatsApp Image 2026-12-12 at 11.19.44.jpeg` | Consumer catalog — Electrical | NOT_AUDITED | - | - | - | - | - |
| 61 | `WhatsApp Image 2026-12-12 at 11.19.44 (1).jpeg` | Consumer catalog — Repair | NOT_AUDITED | - | - | - | - | - |
| 62 | `WhatsApp Image 2026-12-12 at 11.19.45.jpeg` | Consumer catalog — Cleaning | NOT_AUDITED | - | - | - | - | - |
| 63 | `WhatsApp Image 2026-12-12 at 11.19.45 (1).jpeg` | Edit company | NOT_AUDITED | - | - | - | - | - |
| 64 | `WhatsApp Image 2026-12-12 at 11.19.45 (2).jpeg` | Company profile hub | NOT_AUDITED | - | - | - | - | - |
| 65 | `WhatsApp Image 2026-12-12 at 11.19.45 (3).jpeg` | Employee week schedule (calendar grid) | NOT_AUDITED | - | - | - | - | - |
| 66 | `WhatsApp Image 2026-12-12 at 11.19.46.jpeg` | Pro account linking status | NOT_AUDITED | - | - | - | - | - |
| 67 | `WhatsApp Image 2026-12-12 at 11.19.47.jpeg` | Activate employee confirmation | NOT_AUDITED | - | - | - | - | - |
| 68 | `WhatsApp Image 2026-12-12 at 11.19.47 (1).jpeg` | Invite employee | NOT_AUDITED | - | - | - | - | - |

Note: row 52 file mapping in `docs/business/BUSINESS_IMPLEMENTATION_MATRIX.md` pointed at ref 54's file; correct file is `11.19.40 (4).jpeg` (corrected above).
