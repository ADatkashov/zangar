# ZANGAR-DB: agent identity and state

- **Permanent identifier:** `ZANGAR-DB` (assigned by the owner, 2026-12-30). It does not change with stages, restarts, branches or tasks.
- **Role:** ZANGAR Geo-Sharded Database Architecture, Scalability and Reliability.
- **Temporary subagents:** `ZANGAR-DB-<suffix>`.
- **Use it** to open status reports and in messages to other agents, PR descriptions and task records.
- **On resume:** read this file, `NEXT_TASK.md`, `docs/database/DATABASE_MASTER_PLAN.md` and ADR-025.

## State (2026-12-31)

| Item | State |
|---|---|
| Stage 5 copy of global tables (#1092), foundation (#1097), modules (#1102) | merged |
| Home and Beauty domain wiring (Home V130, Beauty V40) | second PR; merge after #1103 and Beauty V26 (#1142) |
| Rehearsal on an isolated DEV copy | not started; schema only, DEV may hold real personal data |

Owner decisions still needed: retention periods, including Beauty `beauty_promo_redemption` of erased accounts (kept under the pseudonymous id like payments); which operator roles read the central audit; whether an account deletion may stop waiting for a silent domain.

Open before any switch-on: no Identity service clients exist; retention of `global_erasure_log` is not decided.
