# Screen 10 - Dashboard (Главная)

Reference: `design/home-services/pro/WhatsApp Image 2026-12-12 at 22.22.29 (1).jpeg`. Capture: headless render `capture pro 10 home` at 450x800 (not device/DEV verified).

## Round 1 (before) - discrepancies
| # | Element | Severity | Finding |
|---|---------|----------|---------|
| 1 | Banner "Новый заказ" | major | Always shown above the counters; reference 10 has none (that is ref 14) |
| 2 | Next order card | major | Ref 14 variant (pill, number, chevron rows, Принять/Детали) shown instead of the quiet ref 10 card |
| 3 | Availability title/subtitle | minor | 19.5/15.5 sp wraps to 3 lines; reference title is one line |
| 4 | Avatar photo | kept deviation | No photo API and no licensed image: neutral silhouette |
| 5 | Address row | kept deviation | Reference shows a street; real job address is shown (honest data, differs from mock) |

## Round 2 (after) - fixes
- Banner + detailed card only when an assigned order exists AND the notification feed has an unread entry (ref 14 state); otherwise quiet ref 10 layout (tool tile, title + "Назначен" badge, address, time, full-width "Открыть заказ").
- Availability title 17.5 sp, subtitle 13.5 sp (subtitle still wraps to two lines at 450 dp; minor, kept).
- Remaining deltas (minor): section spacing ~2% tighter than reference; slot shown as "22 дек, 14:00 - 16:00" (real slot) instead of "Сегодня, 14:00 - 15:30" (mock).

Dark: `after-dark.png`. Tests: Pro analyze clean, 85 passed.
