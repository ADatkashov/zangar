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
| Home and Beauty wiring, merged with #1102 and main | branch `s5-domains`, local, not pushed (`ZANGAR-DB-MERGE`) |
| Beauty switches split, erasure replay, e2e step in `platform-core.yml` | branch `s5-final`, local, not pushed (`ZANGAR-DB-FINAL`) |
| Marketing audiences of #1094 wired into the channel (consents, restrictions, holds, backfill) | branch `s5-audience`, local, not pushed (`ZANGAR-DB-AUDIENCE`) |
| End-to-end checks and rollback (Home, Beauty, platform-core) | passed locally with synthetic data; CI step not yet run |
| Rehearsal on an isolated DEV copy | not started; schema only, DEV may hold real personal data |

Migration numbers taken: Home V120 (#1102), V130+ (`s5-home`); Beauty V40+ (`s5-beauty`). Home V106–V119 and Beauty V25 are on main (#1094); Home V121–V124 are in Security & Trust's open #1103. V120 has to reach main and DEV before V121 (Flyway runs in order), so #1102 merges before #1103, or one of them is renumbered.

Owner decisions still needed: retention periods, including Beauty `beauty_promo_redemption` of erased accounts (kept under the pseudonymous id like payments); which operator roles read the central audit; whether an account deletion may stop waiting for a silent domain.

Open before any switch-on: no Identity service clients exist; retention of `global_erasure_log` is not decided.
