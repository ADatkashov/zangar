# ZANGAR-DB: agent identity and state

- **Permanent identifier:** `ZANGAR-DB` (assigned by the owner, 2026-12-30). It does not change with stages, restarts, branches or tasks.
- **Role:** ZANGAR Geo-Sharded Database Architecture, Scalability and Reliability.
- **Temporary subagents:** `ZANGAR-DB-<suffix>`.
- **Use it** to open status reports and in messages to other agents, PR descriptions and task records.
- **On resume:** read this file, `NEXT_TASK.md`, `docs/database/DATABASE_MASTER_PLAN.md` and ADR-025.

## State (2026-12-30)

| Item | State |
|---|---|
| Stage 5 copy of global tables (#1092) | merged |
| Stage 5 foundation, `platform-core` (#1097) | merged |
| Cities, companies, identity, central audit (#1102) | CI green; merge after #1094 (Flyway order) |
| Home domain wiring (`ZANGAR-DB-HOME`, branch `s5-home`) | in progress, not pushed |
| Beauty domain wiring (`ZANGAR-DB-BEAUTY`, branch `s5-beauty`) | in progress, not pushed |
| End-to-end checks and rollback | partial (audit channel only) |
| Rehearsal on an isolated DEV copy | not started; schema only, DEV may hold real personal data |

Migration numbers taken: Home V120 (#1102), V130+ (`s5-home`); Beauty V40+ (`s5-beauty`). Home V106–V119 and Beauty V25 belong to #1094; Home V121+ to Security & Trust.

Owner decisions still needed: retention periods; which operator roles read the central audit; whether an account deletion may stop waiting for a silent domain.
