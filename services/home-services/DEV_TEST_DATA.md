# DEV test data (synthetic only)

Everything here is synthetic and exists only in the DEV environment (`zangar-identity-dev`, `zangar-dev-home-services`).
No real people, phones or addresses. No secrets are stored in this file.

## How it is created
Dispatch the workflow **Home Services DEV Device Fixtures** on `main` (input: base64 of a public PEM certificate;
the Control operator password and authenticator key are returned only as an encrypted artifact for that certificate).
Script: `services/home-services/ops/dev_device_fixtures.py`. It refuses to run twice once the operator exists.

## Accounts
| App | Login | Phone (synthetic) | Role |
|---|---|---|---|
| Client | `zangar-demo-client` | `+77019990001` | customer |
| Business | `zangar-demo-business` | `+77019990002` | business (partner owner) |
| Pro | `zangar-demo-pro` | `+77019990003` | pro (specialist Ерлан Омаров) |
| Control | `zangar-demo-control` | n/a, password + authenticator | control (operator Дана Алимова) |

Phone sign-in code: the fixed 6-digit `ZANGAR_OTP_TEST_CODE` stored in the Render env of `zangar-identity-dev`
(not in Git). Enter the phone, then that code.

## Services and orders
Partner: «Мастерская «Дом в порядке» · DEV» (city: almaty, hours 09:00-18:00, 60-minute slots).

| Service (all marked «· DEV») | Price from, ₸ | Order state after seeding |
|---|---|---|
| Замена кухонного смесителя | 8500 | pending (awaiting Business confirmation) |
| Замена розетки | 6500 | confirmed and assigned to the specialist |
| Прочистка сифона | 7500 | completed, with an open dispute |

Also seeded: one open support question from Client (about the first order), visible in Control.
Test address: «Учебный проезд, 12 (тестовый адрес)».

## What to test where
- Client: browse the three services, view orders, open a support request, notifications.
- Business: queue shows 3 requests; confirm/decline the pending one; assignment sheet; service/price editor.
- Pro: jobs for orders 2 and 3; run accept, depart, arrive, start, complete on order 2.
- Control: Overview counters (1 dispute, 1 support question); review the dispute; reply to the support question.
