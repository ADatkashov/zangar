# Acceptance

The platform is **not complete**. This is the first working increment.

## Verified 2026-12-30 (local, in the ORCHESTRATOR cloud container)
- Java: 12 integration scenarios over HTTP on PostgreSQL 16, 0 failures (runtime faked by the test).
- Python: 10 tests of runner, adapter, client and monitor (runtime faked).

## Real runtime pilot (Claude Code CLI 2.1.358, repository main c56a900a)
ZANGAR-CTO and ZANGAR-COO were run as new local headless agents; no existing chat was touched.

| Scenario | Result |
|---|---|
| assignment, receipt, result with evidence | CTO answered from the service registry; correct |
| independent check | a separate COO run verified it and returned APPROVE; the pilot script submitted that verdict |
| dependent task | not started until the dependency was accepted |
| agent-to-agent message | delivered, acknowledged, changed the answer (language) |
| rework with resumed session | same session id, reviewer's note followed |
| cancel of a working agent | stopped, run CANCELLED, task BLOCKED |
| GitHub read-only sync | 15 open pull requests, main without `main-gate` status at that moment |

Estimated usage of the pilot runs: about 0.10 USD under the existing subscription (CLI estimate, not a charge).

Not exercised against the real runtime: restart of the server during a run, emergency stop, approval-gated task.
The server restart between pilot steps kept state.

## Not done
3D office (the dashboard is a flat floor view) · management agents as standing roles with their own policies ·
automatic decomposition by CTO/COO (plan import exists, no generator) · automatic review dispatch · knowledge base ·
roadmap, kanban, incidents, settings views · reports · metrics and tracing · task-to-pull-request and CI linking,
webhooks · budget forecasts and alerts · write-capable runs (branches, pull requests) · Codex, OpenCode, Paperclip
adapters · connection of the 15 existing chats · OS sandbox · load tests · independent QA and security acceptance.

## Roadmap (next first)
1. Write-capable runs in an own branch with draft pull request, behind a per-agent grant; security review first.
2. Automatic independent review and plan generation (CTO, COO, CPO runs).
3. Task to pull request and CI linking; reports.
4. Full dashboard and 3D office on real events.
5. Staged rollout of existing agents (handoff with state files, never a second copy).
