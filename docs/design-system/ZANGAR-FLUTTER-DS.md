# ZANGAR-FLUTTER-DS: state

**Permanent identifier: `ZANGAR-FLUTTER-DS`** (owner's assignment, 2026-12-30). Used in reports, messages to other
agents, pull requests and task records. It does not change with stages, sessions, branches or tasks. Temporary
subagents are named `ZANGAR-FLUTTER-DS-<ROLE>`. Other agents' identifiers are not taken or renamed.

## Zone of responsibility

| Mine | Not mine |
|---|---|
| `packages/zangar_design` (shared tokens, themes, widgets, showcase, golden tests), Figma-to-Flutter mapping, DS versions, conformance of the four apps | `apps/*` (Client, Business, Pro, Control agents) |
| `scripts/design_*.py`, `docs/design-system/` except `v3/`, `v3.1/` | Figma V3 and V3.1 (design and acceptance team, read-only for me) |
| `.github/workflows/design-system.yml`, `design-package.yml` | other workflows (CI/CD lead), services, database |

A change in `zangar_design` reaches all four apps: keep it additive, or agree it with the app agents first.

## Gates for porting screens

1. The block (app x direction) is `FIGMA_ACCEPTED` in `registry/readiness.json`, with the acceptance team's record.
2. The owner has given permission to implement that block (`ownerPermission`, the date).
3. The accepted V3.1 node of each screen is recorded (`screens.<id>.v31NodeId`).

On 2026-12-30 no block passes gate 1, so no screen was ported.

## Checkpoint 2026-12-30

Done (branch `claude/adoring-darwin-x4onw9`): breakpoint tokens 1.1.0; adaptive, reduced motion, loading / no access /
session expired states, tenge format; showcase with a viewport x text size x language x theme x app matrix; readiness
registry and check; V3.1 component inventory; apps audit ([APPS_AUDIT.md](APPS_AUDIT.md)); migration plan
([V31_MIGRATION.md](V31_MIGRATION.md)).

Verified locally with Flutter 3.50.1: `zangar_design` analyze and tests; analyze of Business, Pro and Control; the
design script tests. Not run: the apps' tests, Client analyze (its maps SDK comes from another repository), any device.

Merged by #1104 (squash `ca23b94`, 2026-12-31; 29 checks and `ci-gate` green on head `89658341`). Nothing deployed.
Kazakh weekdays follow Unicode CLDR (Sunday `Жс`); the owner can override.

Merged by #1128 (squash `1f58eed`, 2026-12-31): `zWeekdayShort`, `zDayMonth`, `zClock` with CLDR words; `ci-gate` green
on head `52e0f6f`.

Next: the shared unsaved-changes guard (request R1) needs the four app agents' agreement; Code Connect templates need the
published V3.1 library; screen porting and new V3.1 components need an accepted block and the owner's permission.

Owner's split (2026-12-30): app agents implement their screens; new reusable widgets are built here. Reports start with
ZANGAR-FLUTTER-DS. Matrices, requests, dependencies, versions and deviations: [COORDINATION.md](COORDINATION.md).
