# Security, approvals and budget

- Loopback bind by default. Deny by default. Owner token (from the environment, 32+ characters) and runner tokens
  (issued per agent list, stored as SHA-256, revocable). A runner cannot reach owner endpoints.
- The runner grants only Read, Grep, Glob, whatever the server says; no user or project settings, no MCP servers;
  Tower, GitHub, cloud and database variables are removed from the agent's environment. A run that changed files fails.
- Server text is shown with `textContent`; content of tasks, messages and files is labelled as data in the prompt.
  That lowers prompt-injection risk, it does not remove it: read-only tools are the actual limit.
- Risk classes PAID, CLOUD_RESOURCE, PRODUCTION, IRREVERSIBLE_MIGRATION, DATA_DELETION, FINANCIAL,
  PRIVILEGE_ESCALATION need the owner's approval: bound to the task text, single use, at most 7 days.
- New spending limit is 0: the only adapter uses the existing login and `ANTHROPIC_API_KEY` is never passed to it.
  Cost figures are the CLI's estimate, not charges. Daily run and parallel limits bound usage.
- Emergency stop: no new claims; live runs are told to stop on their next heartbeat.
- Audit log: append-only, enforced by a database trigger.

## Known gaps (not reviewed by ZANGAR-SECURITY yet)
- The risk class is declared by whoever creates the task; it is not inferred from the text.
- The agent process runs as the runner's OS user. Reads outside the worktree are refused by the CLI permission mode
  (checked with CLI 2.1.358 without `--allowedTools`), not by an OS sandbox, which is still needed as a real boundary.
- The asker of a decision picks its category, so it can steer who answers. Only the owner should rely on answers about
  money or production.
- Sizes of descriptions, messages and reports are not bounded by the service.
- Risk work is given only its approved title and description: the runner leaves out messages and review comments.
- One owner token, no per-person accounts, no TLS: local use only.
- A runner token authenticates the runner, not the individual agent: one runner can act for all agents on its list.
- No per-token or per-task money limit is enforced (there is no metered runtime to enforce it on).

## Independent review

A run is never reviewed by the agent that did it, nor by another agent id of the same runner token. Give the
reviewing runtime its own token. The owner may always review.

`github_sync` still needs the owner token although it only posts observations; a narrower role is not built yet.
