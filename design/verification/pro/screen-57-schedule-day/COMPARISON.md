# Screen 57 - Day schedule
Round 1 audit (no code change). Structure matches: day mode, date picker row with prev/next, time rail with order cards, Добавить доступное время. Deviations: no Перерыв blocks (no break data in the API); status badges truncated at 369dp (В pa.../При...) - minor defect to fix in a later round; screen title is in the header band in the reference. Status stays AUDITED.

## Round 2 (fix + compare, 2026-12-22)
Defect from round 1: status badge text truncated at 369 dp (`В ра...`, `При...`). Fix: `ScheduleJobTitleRow` (lib/ui/schedule_job_title_row.dart) wraps order number and pill, so the pill drops to its own line instead of ellipsizing; `ProStatusPill` got an optional `maxLines` (null = wrap, clip); time rail uses FittedBox; date label may wrap to 3 lines; the decorative wrench tile is dropped above 1.3x text scale.
Evidence: before.png / compare-round1.png (369 dp, truncated), compare-round2-a.png (first fix, pill adjacent), compare-round2-final.png (369 dp, full labels `В работе`, `Принят`, pill right aligned as in the reference), after-369.png, after-320-200pct-kk.png (320 dp, 200 % text, kk: full `Жұмыста`, `22 желтоқсан`). Regression test: shell_test.dart "schedule day badges are never truncated" at 369/450/320 dp and 320 dp x2 text.
Remaining deltas (kept, recorded): reference header band/back chevron/avatar vs the app shell header; no `Перерыв` blocks and no rail hour ticks (no break data in API); reference shows only 08:00-style rail with per-order chevron; day card colours follow design tokens not the reference's pale tint exactly. Status stays DESIGN_IN_PROGRESS pending owner sign-off.

## Round 2026-12-24 (compare-final.png: reference | capture | 50% overlay)
No layout change (time rail extracted into a shared widget).
Remaining: «Перерыв» block (no break data); intermediate end-time ticks and per-card chevrons (minor); shell header.
Verdict: PASSED visual comparison with the recorded deviations.

## 2026-12-24: extra blocks removed from the day view
On DEV the company work-schedule card and the availability banner sat under "Добавить доступное время"; the reference ends there. They now show on week and month only (availability stays on Home and behind the button). Evidence: `after-day-only.jpg` (headless render, not a device). Kept deviations: brand header instead of the green bar, day/week/month switch, no break rows (no data).
