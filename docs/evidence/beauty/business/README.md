# ZANGAR Business, Beauty workspace: captures and deviations

Captures: `apps/zangar_business/test/beauty_capture_test.dart` (390x844, fake Beauty service; the client name and masked
phone are filled to show the layout of a server that sends them). Reference: Business Design V2
(`design/home-services/business/v2/`, `domain('beauty')`) first, then `design/beauty/business/`. Two compare rounds.

## Kept deviations

| Reference element | Shown instead | Reason |
|---|---|---|
| Free slot «+ Свободное время», «Создать запись» in the header | «Добавить запись» under the calendar day | walk-in and phone visits go through `POST /partner/appointments` |
| Client name, phone, avatar, chat | name and masked phone only when the appointment JSON carries them, salon-typed contact marked unverified; no chat | backend branch `claude/beauty-backend`; no chat service |
| Steps «Клиент ожидается», «Клиент пришёл» | the server's statuses (pending to completed) | no check-in status |
| Commission tile «0 ₸» | «Ждут проверки», «Средний чек» | no commission data to claim |
| «Проверен» badge, «Филиалы», «Клиенты», «Безопасность», «Поддержка», «Ответить» on a review | absent | no API (passkeys stay in the Home Services profile) |
| Load percentage, rooms, per-specialist prices | absent | needs schema |
| Accent #4C32BF, soft/line/background tones, card radius 17, hero gradients | app theme violet; gradients and radius local in `beauty_v2.dart` | no such tokens in `packages/zangar_design` |
| Domain control on every page | root screens only | switching from a pushed page would drop its stack |
| Dashboard «ZANGAR Business» date «Вторник, 29 декабря» | medium date | platform localization |

Server-dependent screens (manual booking, specialist hours and breaks, finance report) follow the API of
`claude/beauty-backend`; on a server without reports finance falls back to totals computed from bookings.
