# Runtime adapters and integrations (checked 2026-12-30)

| Runtime | State | Start | Receipt | Result and logs | Cancel | Resume | Pause | Usage |
|---|---|---|---|---|---|---|---|---|
| Claude Code headless (CLI 2.1.358) | implemented, verified | yes | first model message | result, tool log | kills process group | same runner, same worktree | no | CLI estimate |
| Existing cloud chats | manual handoff | no | no | no | no | no | no | unknown |
| Codex CLI | not installed, not implemented | | | | | | | |
| OpenCode | not installed, not implemented | | | | | | | |
| Paperclip | evaluated, not adopted (ADR-026) | | | | | | | |
| GitHub Issues workflow | not implemented | | | | | | | |

"Cannot" for cloud chats refers to the Tower. A Claude Code cloud session with the claude-code-remote tools can list and
message other sessions; the Tower has no API to that and does not pretend to.

GitHub: `python3 -m scripts.ai_tower.github_sync --repo owner/name` reports open pull requests and the `main-gate`
status. Attribution only by an explicit `ZANGAR-*` title prefix. Reports older than one hour show STALE.

Claude Code flags used: `-p --output-format stream-json --verbose --tools --allowedTools --permission-mode dontAsk
--strict-mcp-config --setting-sources '' --max-turns --session-id|--resume`. `is_error` decides success.

Terms: headless use with a subscription login is documented for scripts, but Anthropic's legal page describes plan
limits as ordinary individual use and points services to API keys
(https://code.claude.com/docs/en/legal-and-compliance). An always-on fleet on one subscription is the owner's decision
to confirm with Anthropic; an API key is a paid service and is not used.
