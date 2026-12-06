# Super App design review (2026-12-06)

Method: PNG downloaded through the Stitch MCP and inspected visually. Contrast values were NOT measured from pixels.

| Screen | Result |
|---|---|
| SH-001 Главная (light) | OK: platform shell, one active service, dashed «Скоро» block, status icon+text, sans-serif. DEFECT (fixed in v2 `2404bda5…`, v2 not re-inspected): third quick-action chip «Поддержка» clipped. |
| SH-001D Главная (dark) | OK: chips fully visible (wrap to 2 rows), amber pending pill, primary button readable. Minor: indigo service chip on card is low emphasis. |
| SH-004D Профиль (dark) | OK. DEFECT: top bar differs from SH-001D (centred wordmark, location icon without label) — unify the shell top bar across tabs. |

Known tool quirks: Stitch generated ROUND_EIGHT although ROUND_TWELVE was set; generated dark primary token is `#c9d1ff`/`#a5b4fc` (not the `#b8c4ff` from TOKENS.md) — reconcile with `zangar_design` before Flutter work.

## Second pass (screens opened as PNG)

| Screen | Result / defects |
|---|---|
| SH-002/003/004 + dark v2 | Top bar unified (wordmark, location chip, bell). Residuals: dark Сервисы bell sits in a circular button; dark Заказы bell dot is yellow (others red); small vertical offsets; dark Профиль active pill wider. Not fixed. |
| SH-005, AUTH-001 | Opened earlier: OK; AUTH sparse but acceptable. |
| FV-001 Future Vision | OK: badge «Future Vision · концепция», 8 service tiles, map block, active orders, ZANGAR Plus. Concept only, must not be implemented. Minor: second active-order card clipped (horizontal scroll, intentional); Plus subtitle truncated with «…». |
| HS-M01 Домашние услуги (модуль) | OK: back «← ZANGAR», module title, module nav (Услуги / Заказы сервиса), «Выйти в ZANGAR». Defects: top bar differs from the shell standard (no bell, location chip overlaps title area); «Выбрать» buttons not equal to token radius (pill); global bar correctly hidden. |
| PRO-S01 | OK: no dependency on Home Services in chrome except service chip; «+ Подключить сервис» is a working-looking action with no backend (flag). Mock data (Медею, times) is illustrative only. |
| BIZ-S01 | OK: empty states, «Скоро» for schedule/finance. Defect: title «ZANGAR Business» wraps into two lines next to org selector; org selector text wraps. Not fixed. |
| CTRL-S01 | OK: tablet/desktop sidebar, honest empty data, «Скоро» tags. Defect: large empty area below content; «Споры» and «Заказы» not marked «Скоро» although no backend is confirmed (check). |
| DS-001 component sheet | OK: buttons, inputs, tile, order card, status pills (icon+text), skeleton/empty/error/offline, language sheet, confirm dialog. Stitch roundness is 8, TOKENS.md says 12 — Flutter `zangar_design` stays authoritative. |

Not re-generated or edited in this pass: no defect above was fixed through Stitch yet; the screens remain as listed. Statuses VERIFIED apply only to screens opened as images.

## Third pass (fixes and new screens, all opened as PNG)

Fixes confirmed: HS-M01 v2 (top bar: back+ZANGAR, location chip, bell with dot, title row), BIZ-S01 v2 (wordmark and organization chip on one line), CTRL-S01 v2 («Скоро» on Заказы/Споры, «Журнал действий» fills the empty area). Residual on CTRL-S01 v2: KPI card «Открытые споры» and text «Открытых споров нет» still contradict the «Споры — скоро» title.

New screens (light only): AUTH-002 SMS code, SH-006 search, SH-007 notifications, SH-008 addresses, SH-009 settings, SH-010 support.
Defects, NOT fixed: SH-006 placeholder is truncated («…или зак»); SH-009 title is centred while the other sub-screens are left-aligned; SH-010 contains invented product claims («Отвечаем в течение пары минут», «Бесплатная отмена за 2 часа») — must be confirmed or removed before Flutter; SH-008/SH-009/SH-010 have no dark variant; AUTH-002 resend is a timer text only (no active resend state).
