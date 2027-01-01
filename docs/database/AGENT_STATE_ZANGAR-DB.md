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
| Beauty DEV at V41 (ZANGAR-BEAUTY) | rehearsal 53042749709, restore point `br-sweet-wave-bhniqqqs`, migrate 53044265954, deploy 53045043213, smoke 53046170275; checked: 0 failed, 0 invalid indexes, 0 unvalidated constraints |
| Platform Core DB rehearsal (mode=verify) | run 53046670155 on Neon branch `br-young-math-bgmxzi28`: 1 + 5 migrations, second run no-op, grants checked, temporary login locked |
| Home DEV redeploy (#1219, no migration) | deploy 53065274688, DEV smoke 53066636369 |
| Home DEV at V132 (#1225) | rehearsal 53069389342, migrate 53069942329, deploy 53070383916; restore point: PITR 2027-01-01T01:34:12Z, LSN `0/50C69A8`, 6 h history only (snapshot limit 1, branch limit 10 reached); first smoke 53070786100 failed (shared hourly SMS budget spent); with #1235 deploy 53073254285, smoke 53074050697 passed |
| Home DEV at V133 (#1242) | rehearsal 53075170754, migrate 53075407115, deploy 53075721514, smoke 53076046024; grants on `specialist_time_off` present; restore point: PITR 2027-01-01T02:23:18Z, LSN `0/5121458` (6 h) |
| Home DEV at V134 (#1249) | rehearsal 53084998144, migrate 53085209777, deploy 53085342409, smoke 53085645195; restore point: PITR 2027-01-01T03:56:28Z, LSN `0/519D258` (6 h) |
| Home DEV at V135 (#1272) | rehearsal 53090913400, migrate 53091117682, deploy 53091302280, smoke 53091671683; restore point: PITR 2027-01-01T04:54:23Z, LSN `0/52250B0` (6 h) |
| Beauty DEV at V42 (#1299, rolled out by ZANGAR-BEAUTY) | rehearsal 53106260982, migrate 53106553671, deploy 53106730409, smoke 53107124373 |
| Home DEV at V136 (#1310) | rehearsal 53112440280, migrate 53112758301, deploy 53112959928, smoke 53117094825; restore point: PITR 2027-01-01T08:24:23Z, LSN `0/533B8F8` (6 h) |
| platform-core on DEV | live since 2027-01-01 (ZANGAR-CLOUD: Terraform Apply 53172147776, DB 53172313706, deploy 53172605687); no service reads `platform_db` |
| Global channel on DEV | on since 2027-01-01 (#1391, run 53177781996; identity and trust); Home backfill reconciled with no differences; account deletion end to end passed (run 53196557202). Companies and cities off; PROD untouched |

