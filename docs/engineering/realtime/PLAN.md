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
| 5 | DEV: migrate, deploy, smoke, cross-app checks; Android, iOS, Control Web | lead session | not started |

Not verified: any run against a deployed backend or Keycloak, physical devices, real GPS and permission dialogs.

Known limits:
- Master availability is not sent to clients, so booking slot pickers still rely on the server refusing a taken slot.
- No signal for catalog, geography, marketing, settings, admin lists or evidence photo uploads; those screens reload as before.
- Control shows no call-request signal; the Android build of Control (direct socket, no BFF) is untested.
- The apps pass no user id to the realtime host: switching user goes through sign-out, which drops the connection.

Coordination: #997 (`app.dart` of all four apps) is merged into this branch.
