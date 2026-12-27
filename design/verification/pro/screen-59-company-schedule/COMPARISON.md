# Screen 59 - My work schedule (read-only)
Round 1 audit (no code change). Reference is a dedicated screen with tabs Расписание/Календарь/Доступность, week strip and Рабочее время/Перерыв/Недоступен blocks; the app shows the read-only company schedule as a card (Пн-Вс hours + explanation) inside the Schedule tab. GAP major: no dedicated screen, no breaks/unavailable blocks (company schedule API has weekday start/end only). Business rule kept: schedule is set in ZANGAR Business, read-only here. Status stays AUDITED.

## Round 2 (re-inspected, no code change)
Reference = Расписание/Календарь/Доступность tabs, week strip, day timeline (work/break/unavailable), "Мой рабочий график" summary card. App = company working hours list per weekday (read-only, backed by the company schedule API) plus the availability toggle. The API provides weekday hours and days off only: no breaks, no per-day timeline of blocks, no calendar tabs inside this screen (tabs are the app-wide Расписание segments). Kept deviation, honest absence; no fake rows. Status stays AUDITED (GAP major vs reference, API-bound).

## Round 3 (2026-12-23) - compare-round3-summary.png
Code: new `schedule_summary.dart`; the company card is titled «Мой рабочий график» (reference) and starts with the read-only summary rows «Рабочие дни: Пн – Пт» and «Рабочие часы: 09:00 – 18:00» computed from the real company schedule (`/api/v1/pro/schedule`); shown only when the schedule has days. The per-weekday list and the Business-owned note stay below.
Remaining (API-bound, honest absence): Перерыв row and «Недоступен 18:00-24:00» timeline blocks (no break data), the Расписание/Календарь/Доступность tabs inside the screen, dedicated route, info card «График установлен компанией» (the note text below carries the same fact). Status stays AUDITED.

## Round 2026-12-24 (compare-final.png: reference | capture | 50% overlay)
Fixed (GAP major closed): dedicated «Мой рабочий график» screen, opened from the schedule card: Расписание / Календарь / Доступность tabs (Календарь returns to the month view, Доступность opens screen 60), company-owned card, week strip, «Рабочее время» and «Недоступен, вне рабочего графика» blocks from the real company schedule, summary card. Empty/failed schedule is stated honestly.
Remaining: «Перерыв» and split working time (contract has one start/end per weekday); inner Неделя/Месяц toggle (the Календарь tab covers month); info icon on the company card (no action behind it); shell header.
Verdict: PASSED visual comparison with the recorded deviations.
