# ZANGAR Pro, Beauty workspace: design comparison

Captures: `apps/zangar_pro/test/beauty_capture_test.dart` (390x844, light and dark, fake backend with test data).
Reference: `design/home-services/pro/v2/ZANGAR_Pro_Design_V2.html` (`domain('beauty')`), rendered headless.
No "before" captures: the workspace is new.

## Rounds

1. Found: month shown as "2026 2026" (major); calendar day not in time order (major, fake backend now orders like the
   server); availability switch dark on the green hero (minor); "Прочитать все" instead of the reference wording (minor).
2. All four fixed; bookings now list what is ahead first.

## Deviations kept

| Reference | App | Reason |
|---|---|---|
| "Мой доход", "Подтверждённый доход" | visits the salon marked paid, labelled as payments to the salon | no payout rules or income endpoint |
| "Комиссия 0 ₸" | absent | no commission data |
| 6-step progress with "Клиент ожидается/пришёл" | 4 steps | the server has no such statuses |
| Chat button, "Ответить" on reviews, Support, Photos | absent | no Beauty API |
| Client name on reviews | service name | reviews carry no client |
| "Отменённые" chip | "Не пришли" | the specialist list has no cancelled visits |
| "Заблокировать время", "+ Свободное время" | absent | the schedule is read only; own hours, breaks and time off are shown, the salon changes them |
| 4 day cells | Monday to Sunday with week arrows and visit counts | needed to reach other weeks |
| Pink accent bar in the timeline | V2 accent | no shared token for it |
| Header scrolls with the page | header and domain switch stay fixed | loading and error states keep them |
| City in the home header | city and salon on the availability card | same data, one place |

Client name and masked phone are drawn when the server sends `clientName` / `clientPhoneMasked`; the captures use
test values. The salon invitation code screen has no reference in the prototype and follows the V2 components.

Home Services screens of Pro: see `docs/evidence/home-services/pro-v2/README.md`.
