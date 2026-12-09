# DEV test data (synthetic only)

Everything here is synthetic and exists only in the DEV environment (`zangar-identity-dev`, `zangar-dev-home-services`).
No real people, phones or addresses. No secrets are stored in this file.

## How it is created
1. Run **Identity Realm Apply** (mode `apply`) on `main` so DEV gets the Control SMS flow (DEV-only exception, ADR-007 amendment).
2. Run **Home Services DEV Device Fixtures** on `main` (no inputs). It adds the test numbers, deploys Identity so they apply, creates accounts, services and orders.
Script: `services/home-services/ops/dev_device_fixtures.py`. It refuses to run twice once the operator exists.

## Accounts
| App | Login | Phone (synthetic) | Role |
|---|---|---|---|
| Client | `zangar-demo-client` | `+77019990001` | customer |
| Business | `zangar-demo-business` | `+77019990002` | business (partner owner) |
| Pro | `zangar-demo-pro` | `+77019990003` | pro (specialist Ерлан Омаров) |
| Control | `zangar-demo-control` | `+77019990004` | control (operator Дана Алимова), DEV-only SMS sign-in |

All four phones use the same code. Phone sign-in code: the fixed 6-digit `ZANGAR_OTP_TEST_CODE` stored in the Render env of `zangar-identity-dev`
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

## Several apps on one phone
All apps sign in through the phone's system browser, which keeps one Keycloak session per browser. If Business is signed in and you
open Pro (or the other way round), the browser may reuse that session and the role gate refuses it. Sign out in the first app
(this ends its session) before signing in to the next one, or open the sign-in page in a private tab.

## Client Home demo data
Run **Home Services DEV Demo** on `main` with mode `seed` and then `home`: it creates the featured Almaty services "Установка смесителя" (6 000 ₸, Сантехника) and "Монтаж освещения" (5 000 ₸, Электрика) with cover images from `ops/seed/` (crops of the approved reference; synthetic photos). Control marks them featured via `PUT /api/v1/control/services/{id}/featured`. Idempotent. The seeded Home banner (V14) and the 8 home categories come from the migration; the banner art is drawn by the Client app.
