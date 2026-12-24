# Screen 60 - Availability management
Round 1 audit (no code change). Reference has the availability toggle plus work-day chips, work intervals, exceptions and minimum notice. The app screen is the availability toggle only (API supports just available yes/no); days/intervals are company-owned and read-only by rule, exceptions/min-notice are not in the API. GAP major: honest absence, no fake controls. Status stays AUDITED.

## Round 2 (re-inspected, no code change)
Reference has working-day chips, work intervals, exceptions and minimum-notice rows plus Сохранить изменения. The API supports only the availability on/off toggle (company owns the schedule per the reference's own copy), so the app shows the toggle card with an info note and Сохранить; headers/titles differ (Доступность vs Управление доступностью, brand header kept). Adding day/interval editors would be fake controls, so they stay absent until the API exists. Status stays AUDITED (BLOCKED_BY_BACKEND for the editors).

## Round 3 (2026-12-23) - compare-round3-readonly-days.png, after-320-x1.5.png, after-dark.png
Code: the availability screen now loads the real company schedule and shows read-only «Рабочие дни» chips (filled = working weekday) and «Рабочие интервалы» rows (distinct start-end intervals) with the hint that the company owns the schedule. They are not controls (no delete, no «Добавить интервал»): editing is company-owned (Business) and the API has no endpoint. Hidden when the schedule is empty/unavailable. Narrow screens (< 340 dp): smaller titles, calendar illustration dropped so words no longer break mid-word (verified at 320 dp x1.5 text and dark).
Remaining: «Дополнительно» (Исключения, Минимальное уведомление) - no API; reference toggle row style (ours keeps the app's large hero card, pre-existing ref-12 design); green brand header. Status stays AUDITED (BLOCKED_BY_BACKEND for editors).

## Round 2026-12-24 (compare-final.png: reference | capture | 50% overlay)
Fixed: «Управление доступностью» variant (opened from screen 59): subtitle, compact switch row, day chips with check marks, intervals, «Сохранить изменения». The ref 12 layout stays for the home entry.
Remaining (no API, company-owned): editing/deleting intervals, «Добавить интервал», «Исключения», «Минимальное уведомление». Switch text is the truthful one (no «clients see you in search»). Pushed screen without bottom nav; shell header.
Verdict: PASSED visual comparison with the recorded deviations.
