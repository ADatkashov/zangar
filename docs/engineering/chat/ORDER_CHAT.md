# Order chat: plan and contract

Decision: `architecture/adr/022-order-chat.md`. API: `services/home-services/api/openapi.yaml` (`OrderChat*`).

## API
| Who | Read | Send | Receipts |
|---|---|---|---|
| Client | `GET /api/v1/booking-requests/{id}/chat` | `POST .../chat/messages` | `PUT .../chat/receipts` |
| Pro | `GET /api/v1/pro/jobs/{id}/chat` | `POST .../chat/messages` | `PUT .../chat/receipts` |
| Control | `GET /api/v1/control/orders/{id}/chat` (case + `CHAT_REVIEW`, audited) | - | - |

`GET` takes `before` (older page), `after` (catch-up after a reconnect), `limit` (default 50, max 100).
`403 no_case`, `404 order_not_found`, `409 chat_closed|chat_full`, `429 chat_rate_limited`.

Status shown for an own message: sending (not yet accepted), sent (stored), delivered (`seq <= deliveredUpTo`),
read (`seq <= readUpTo`), failed (retry with the same `clientMessageId`).

## Realtime
Topic `chat`, actions `message_created`, `message_delivered`, `message_read`, `chat_closed`, `chat_access_revoked`.
The app re-reads the thread on any of them and after a reconnect.

## Stages
1. Backend: migration, API, signals, push, permission, tests.
2. Shared Flutter module `packages/zangar_chat`, used by Client and Pro.
3. Control read-only view inside a case.
4. CI, merge, DEV deploy, two-device check, screenshots, load test.

## Verification status
Not Production Ready. Updated as evidence arrives; see the readiness table at the end of this file.

## Load test (local, not DEV)
`ZANGAR_CHAT_LOAD=1 ./gradlew test --tests '*OrderChatLoad*'`, 2026-12-27, 4 vCPU / 15 GB container, PostgreSQL 16 in
Docker, two application instances (client served by one, specialist connected to the other).

| Chats | Messages | Wall time | Send to signal p50 | p95 | max | Lost |
|---|---|---|---|---|---|---|
| 10 concurrent | 180 | 2.2 s | 73 ms | 228 ms | 250 ms | 0 |

Each chat sends one message, waits for the signal, then sends the next. This is a smoke-level load figure: it says
nothing about DEV latency, the mobile network or many idle connections.

## Readiness
| Area | State | Evidence |
|---|---|---|
| Backend API, access rules, signals, push queueing | verified locally | Home Services 501 tests (load test skipped there), `OrderChatApiTest` |
| Two instances | verified locally | load test above |
| Security review | four findings fixed | access race for a declining specialist, markers across replacement, blank Unicode body, contract enums |
| Client and Pro UI | verified against an in-memory fake only | `zangar_chat` and app tests; `docs/client/chat/*.png` |
| Control view | verified against a fake only | `support_orders_actions_test.dart` |
| Real backend with the apps, DEV, two devices | not verified | - |
| FCM delivery and tap, encrypted cache on Android and iOS | not verified | - |
| JWT expiry, lost network, app restart on a device | not verified for chat | covered by the realtime package tests only |

Known limit: delivery is recorded only when the other app fetches the thread.
