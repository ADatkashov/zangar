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
| 2 | `packages/zangar_realtime` | lead session | not started |
| 3 | Client, Business, Pro, Control screens; one subagent per app directory | subagents | not started |
| 4 | Control Web BFF relay; CI path filters and package workflow | subagent + lead | not started |
| 5 | DEV: migrate, deploy, smoke, cross-app checks; iOS build | lead session | not started |

Coordination: PR #997 (another session) edits `app.dart` of all four apps; app stages merge `main` before their PR.
