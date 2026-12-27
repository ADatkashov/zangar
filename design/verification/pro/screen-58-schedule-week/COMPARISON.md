# Screen 58 - Week schedule
Round 1 audit (no code change); week grid with per-day order counts as in the reference structure; same header/nav deviations as 56. Status stays AUDITED.

## Round 2 (code change, headless capture 400x800 + 320dp/200%/kk; compare-round2.png, after.png, after_320.png)
Fixed: screen title «Расписание на неделю» (was generic); range «21 – 27 декабря 2026» with year, scaled down to one line at 320 dp; selected-day heading now full weekday + date («Вторник, 22 декабря»), count with proper plural («3 заказа», RU one/few/many, KK single form, EN one/many) in place of bare «3»; week order cards restyled to the reference: flat status-tinted card (green in work/done, blue planned), no outline, order number without «№», service, clock time range, status pill at top right (address omitted as in the reference).
Round 1 -> 2 delta: heading text/plural blocker->closed, card style major->closed.
Remaining (kept): reference timeline (hour rail, «Перерыв» block) is the day view 57, not data-backed for week; reference weekday strip shows no order count (matches); header/nav deviations as 56 (green brand bar, back arrow, bottom nav order, shell-wide); per-service icon is a generic wrench (API has no service icon); status pill is owned by another change («Принят» vs reference «Запланирован» wording).
Checks: flutter analyze clean, flutter test all green.

## Round 2026-12-24 (compare-final.png: reference | capture | 50% overlay)
Fixed: selected day is now an hour timeline (hour ticks, start times, dots, cards) like the reference.
Remaining: «Перерыв» (no break data); card height is content-sized, not proportional to duration; no white containers around strip and timeline, generic icon, shell header/nav (minor).
Verdict: PASSED visual comparison with the recorded deviations.
