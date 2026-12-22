# Current screen

**Order 1 — Order detail (in progress)** · reference `design/home-services/business/WhatsApp Image 2026-12-12 at 11.19.34.jpeg`
(README #18; design matrix «23») · `apps/zangar_business/lib/ui/order_screen.dart` + `order_*` widgets · branch `claude/optimistic-johnson-bk85i3`.

Done this session (local harness evidence only): stepper current-step marker, summary card layout (price + pill, round icon, dividers,
«кв.»), lavender comment box, bottom action bar (Перенести | Заменить мастера). Evidence: `design/verification/business/ref18_order_detail_round2_{after.png,cmp.jpg}`
and the section «Order detail» in `design/verification/business/MATRIX.md`.
Not done / honest absences: see that table (no category, chat, executor photo; «Завершить заказ» blocked by D6; header fade).
Status: UI parity improved, still DESIGN_IN_PROGRESS; not DEV_VERIFIED (no CI run / DEV capture yet).

Section A progress: #18 order detail ✔ (local), #16 orders list ✔ (local: dates Сегодня/Вчера, chevron; deviations in MATRIX.md). #17 incoming order ✔ (local). #19/#23/#24/#25 compared (shared fixes: «кв.», Создан check). Next: re-compare #21/22, #26, #27, #29-32, then run the section gate (merge main, full checks) and mark PR #740 ready.

**Process:** section PRs (see master plan); this branch/PR #740 is section A «Orders» and stays draft while more screens are added.

**Next exact action:** next screen in section A: orders list (README 16), then 17, 19, 23, 24-27, 29-32 with the same before/after loop and one commit each. DEV capture only after the section merges.


## 2026-12-21 — Section A merged
PR #740 squash-merged to main (2f95266), required CI green (foundation-gate, impact, Analyze and test, ci-gate, DEV APK). Includes the central Back-navigation fixes (see NAVIGATION_MAP.md). DEV login verification still owed (needs dispatch of `dev-app-login-capture.yml`, not possible from sandbox). Next: section B (Home/today/notifications 11, 14, 15), then C Services.

## 2026-12-22 — Section B (11, 14, 15)
Compared 2 rounds each (evidence in design/verification/business/MATRIX.md): 11 fixed KPI labels + recent-order rows; 14 matches (no code change); 15 shows order numbers. Statuses stay DESIGN_IN_PROGRESS until CI + DEV verification. Next: section C Services (33–46).

## 2026-12-22 — Section C (33–46)
Compared all 14 (round 1) and re-captured changed ones (round 2): wizard review rows, photo badge, category icons. Gaps are backend-driven (see BLOCKERS B-C1..B-C4). Status stays DESIGN_IN_PROGRESS until CI + DEV verification. Next: section D Team (47–56, 65–68).

## 2026-12-22 — Section D (47–56, 68)
Compared 47–56 and 68 (round 2 for 53, 54). 65–67 pending. Open design items: profile tabs (49/56), dedicated invite screen (68). Statuses stay DESIGN_IN_PROGRESS.
