# Recovery after a usage-limit stop

This covers the existing Claude Code chats. It is separate from the AI Tower service, which does not yet drive them.

## Mechanism

A scheduled task, "ZANGAR recovery: resume stopped agents, hourly report" (cron `9 * * * *` UTC), fires into the
ZANGAR-ORCHESTRATOR session. It is stored by the platform, so it does not depend on a turn or a container running.
Each firing: list sessions, resume only those stopped by a usage limit or a transient error, verify that they are
running, check `main` and open PRs, report.

## Limits

- The task depends on the ORCHESTRATOR session existing. If that session is archived or deleted, recreate the task
  from a new one with the prompt stored in the task.
- A firing during a limit fails itself; the next hourly firing retries.
- A fresh-session-per-firing task was tried on 2026-12-31 and disabled: it had neither the session tools
  (`list_sessions`, `list_events`, `send_message`) nor access to the repository.
- It has not yet been observed to recover from a real limit stop. The 2026-12-31 resume was done by hand from the
  ORCHESTRATOR turn.

## Manual recovery

In any ZANGAR chat that stopped, send: "Лимит восстановлен. Продолжай свою незавершённую задачу из своей ветки и
файлов состояния, проверь main и свои PR, не дублируй других агентов."

## Where an agent's state lives

Its chat history, its pushed branch and pull request, and its own section of `NEXT_TASK.md` or state file under
`docs/`. Uncommitted work exists only in the session's container, so agents push early.

## 2026-12-31 incident

The limit reset at 04:40 Almaty (23:40 UTC, 30 December). The recovery request was processed after the reset, so no
state snapshot could be taken before it. Eight sessions had stopped on the limit (CLOUD, CONTROL, PRO, BUSINESS,
CLIENT, CICD, QA, DB); they were messaged at about 05:05 UTC and shown as working at 05:07 UTC.
