# Realtime implementation plan (started 2026-12-27)

Status is by evidence only. Nothing here is Production Ready.

## Findings that shaped the plan
- No WebSocket code existed. Apps poll (15-45 s) on a few screens; Control does not refresh at all.
- About forty write paths; several write no `booking_event`. Hence database triggers (ADR-021).
- Control Web holds no token: the BFF must relay the socket.
- No specialist location tracking existed.
- Files over the size limit may not grow: apps wire realtime from small new files.
- DEV is one free Render instance: scale-out is proven by tests only.

## Stages
| Stage | Content | Owner of the files | State |
|---|---|---|---|
| 1 | Backend: V83, `realtime` and `tracking` modules, contract, tests, ADR, runbook, alerts | lead session | implemented, local tests |
| 2 | `packages/zangar_realtime` | lead session | implemented, unit and widget tests |
| 3 | Client, Business, Pro, Control screens; one subagent per app directory | subagents | implemented, local analyze and tests |
| 4 | Control Web BFF relay; CI path filters and package workflow | subagent + lead | implemented, BFF tests with a fake upstream |
| 5 | DEV: migrate, deploy, smoke, cross-app checks; Android, iOS, Control Web | lead session | partly done, see below |

Stage 5 on DEV, 2026-12-27:
- V83 migrated (run 52124529521); image `sha256:ec0bc242e8da77655ac5793ca982f662c8100ffccdb8dcd552f63d94078e85b2` deployed (run 52129441112). Rollback target before this work: `sha256:8d5a18f8…c868ac`; V83 only adds tables, functions and triggers.
- Smoke 52132810495 passed with sockets for client, business, Control and Pro: signals and REST replay, en-route location (read by the client, ends on arrival), a second client received nothing, a Control operator without `ORDERS_READ` received no order.
- Android emulator sign-in with APKs from `b72dca9`: Client 52133050978, Pro 52133056544, Control 52133059267 passed; Business 52133053766 signed in and captured Orders and Team, then the emulator crashed. The server counted a STOMP connection for each app (19 = 15 smoke sockets + 4).

Not verified: a screen updating by itself while a second app changes the order, signed-in Control Web (redeployed on 2026-12-27 from main `669f2bbe`; only anonymous responses checked), the Android location card and sharing control (no DEV order was on the way), physical devices, real GPS and permission dialogs. iOS is CI build and launch only.

Known limits:
- Master availability is not sent to clients, so booking slot pickers still rely on the server refusing a taken slot.
- No signal for catalog, geography, marketing, settings, admin lists or evidence photo uploads; those screens reload as before.
- `GET /api/v1/control/orders` (older than this work) needs only the `control` role, while order details, location and realtime need `ORDERS_READ`; an operator without it sees the list without live updates.
- Control shows no call-request signal; the Android build of Control (direct socket, no BFF) is untested.
- The apps pass no user id to the realtime host: switching user goes through sign-out, which drops the connection.

Coordination: #997 (`app.dart` of all four apps) is merged into this branch.
