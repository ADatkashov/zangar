# ZANGAR-QA: agent identity and state

Permanent identifier: **ZANGAR-QA** (assigned by the owner on 2026-12-30). Role: ZANGAR Quality Engineering & Test
Automation. The identifier does not change between stages, sessions, branches or tasks. Temporary subagents are named
`ZANGAR-QA/<suffix>`. Status reports, messages to other agents, PR descriptions and task records carry it.

Task state lives in the "Quality" sections of `NEXT_TASK.md`; open defects in `quality/defects.yaml`.

## Current (2026-12-30)

- PR #1093 (screen walkers: Pro reviews, Business call button, failure screenshot, DEV results): open, waiting for CI
  and a green `main`.
- After the merge: rerun `--verify-pro` and `--verify-business` on new APKs; find why Business today summary is skipped.
