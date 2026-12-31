# Architecture

```
owner browser ──> AI Tower (Spring Boot, loopback) <──> PostgreSQL (zangar_ai_tower)
                      ^            ^
      runner (lease)  |            |  read-only reports
          |           |            └── github_sync (gh api GET)
          v
   Claude Code headless in a detached git worktree per task
```

Modules (ADR-020 layout): `registry`, `task` (tasks, runs, scheduler, reviews), `governance` (approvals, emergency
stop), `collaboration` (messages, decisions), `monitoring` (observations, overview).

## Organisation and registry
`src/main/resources/organization.json` holds the 20 permanent identifiers, floors, managers, competencies, owned paths
and tools. It is loaded on start; identifiers never change. Agent state is computed, never typed in:

| link | meaning |
|---|---|
| MANAGED | a runner token exists, it has reported, and the runtime has confirmed at least one task |
| CONNECTED_UNPROVEN | a runner has reported but no task was confirmed |
| MANUAL_HANDOFF | works in a cloud chat the Tower cannot control |
| OBSERVED | only outside observations |
| NOT_CONNECTED | registered only |

RUNNING requires a live lease. A commit or pull request never produces it.

## Task protocol
1. Owner creates a task (optionally with dependencies, path leases, risk) and assigns it: ASSIGNED.
2. The runner claims it: one live run per task and agent, a parallel limit, a daily limit, no overlapping paths,
   dependencies ACCEPTED or DONE, approval consumed when risky.
3. The runtime answers: the runner acknowledges with the session id. No result is accepted without it.
4. Heartbeats extend the lease and carry cancel / emergency stop.
5. Result: IN_REVIEW. Someone other than the assignee accepts (evidence required) or returns it with a note; the next
   attempt of the same runner resumes the session and sees the note.
6. ACCEPTED, then DONE.

Failure or lost lease: retried with exponential backoff up to the attempt limit, then BLOCKED (dead letter). Risky tasks
are never retried automatically. A plan (`POST /tasks/{id}/plan`) creates at most 20 PLANNED subtasks, 3 levels deep,
acyclic; nothing in it starts until assigned.

## Messages and decisions
Messages are idempotent per sender key, delivered until acknowledged, and a reply chain stops at 8. A question is routed
by category to its responsible agent; budget, legal and Production go to the owner. One record per normalised question;
an answer is written once.

## Quality gates (current level)
Implemented: independent reviewer, evidence required, return for rework. Code review, CI and merge state stay in GitHub;
linking a task to a pull request and its checks is not implemented yet.
