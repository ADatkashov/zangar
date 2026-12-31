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
| Home DEV at V131 (2026-12-31) | rehearsal 53021621879, restore point snapshot `snap-cool-salad-bgrtd243` (expires 2027-01-07, restore not exercised), migrate 53022019296, deploy 53022546185, DEV smoke 53023600524; 0 failed migrations, 0 invalid indexes, 105 orders all with a city; switches off |
| Home DEV redeploy (#1188, no migration) | deploy 53030906073 |
| Beauty rehearsal and DEV apply (V40, V41) | pending: ZANGAR-BEAUTY, after #1183 |
| platform-core on DEV | pipelines and the Terraform switch exist; not deployed (the Apply is the owner's decision); no service uses `platform_db` |

