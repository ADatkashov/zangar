# ZANGAR-DB: agent identity and state

- **Permanent identifier:** `ZANGAR-DB` (assigned by the owner, 2026-12-30). It does not change with stages, restarts, branches or tasks.
- **Role:** ZANGAR Geo-Sharded Database Architecture, Scalability and Reliability.
- **Temporary subagents:** `ZANGAR-DB-<suffix>`.
- **Use it** to open status reports and in messages to other agents, PR descriptions and task records.
- **On resume:** read this file, `NEXT_TASK.md`, `docs/database/DATABASE_MASTER_PLAN.md` and ADR-025.

## State (2026-12-31)

| Item | State |
|---|---|
| Stage 5 code: #1092, #1097, #1102, #1148 (`0a0b2f32`) | merged; every switch off by default; nothing changed in PROD |
| `main` CI on `0a0b2f32` | 10 push workflows green, including the Home + Beauty + platform-core end-to-end run |
| Home rehearsal on a Neon copy of DEV (V121–V124, V130) | passed, run 53007761754, branch `br-ancient-mountain-bgqtdnwh`; DEV itself stays on V120 |
| Beauty rehearsal (V40, V41) | ZANGAR-BEAUTY runs it after #1183 |
| DEV apply of V130 / V40 | not done; needs a free Neon branch for a restore point (10 of 10 used; deleting one needs the owner) |
| platform-core on DEV | not deployed; no service uses `platform_db` |

