# Figma MCP

Official remote server: `https://mcp.figma.com/mcp`
([docs](https://developers.figma.com/docs/figma-mcp-server/remote-server-installation/)). Authentication is a browser
OAuth sign-in; nothing is stored in this repository. Use one connection only: if the plugin or a claude.ai connector
already provides Figma tools, do not add another.

Claude Code: `claude plugin install figma@claude-plugins-official` (fallback:
`claude mcp add --scope user --transport http figma https://mcp.figma.com/mcp`, then `/mcp` -> Authenticate).

Codex: `codex mcp add figma --url https://mcp.figma.com/mcp`.

Cloud sessions use the Figma connector enabled in claude.ai connector settings.

## Verified 2026-12-30 (cloud session, claude.ai connector)
The team is on the Professional plan with a Full seat. `use_figma` writes and reads, variable modes (Light and Dark)
and more than three pages worked. Figma's rate-limit page gives a Professional Full seat up to 5,000 calls per day
(read 2026-12-30, not measured). Keep calls batched anyway.

The earlier Starter/View limits (one mode, three pages, a small call quota) no longer apply. Codex was not tried.
