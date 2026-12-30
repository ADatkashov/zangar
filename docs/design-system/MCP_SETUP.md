# Figma MCP

Official remote server: `https://mcp.figma.com/mcp`
([docs](https://developers.figma.com/docs/figma-mcp-server/remote-server-installation/)). Authentication is a browser
OAuth sign-in; nothing is stored in this repository. Use one connection only: if the plugin or a claude.ai connector
already provides Figma tools, do not add another.

Claude Code: `claude plugin install figma@claude-plugins-official` (fallback:
`claude mcp add --scope user --transport http figma https://mcp.figma.com/mcp`, then `/mcp` -> Authenticate).

Codex: `codex mcp add figma --url https://mcp.figma.com/mcp`.

Cloud sessions use the Figma connector enabled in claude.ai connector settings.

## Verified 2026-12-29 (cloud session, claude.ai connector)
| Check | Result |
|---|---|
| `whoami` | OK: team on Starter, View seat |
| `create_new_file` | OK (drafts) |
| `use_figma` write (variables, components) | OK in the drafts file, although Figma's docs list write-to-canvas for paid plans |
| Variable modes | refused: "Limited to 1 modes only" |
| Pages per file | refused above 3 |

Not verified: `get_design_context`, `get_screenshot`, `get_variable_defs` (see quota). Codex was not tried.

## Quota
Figma's docs give View seats about 20 read calls per month. In practice (observed 2026-12-29) `use_figma` counts
against the limit too: after the library was built, a write and then a read-only `use_figma` call were refused. The
reset date is unknown. Therefore: batch work into few calls, and do not plan on MCP calls until the limit resets or
the owner chooses a paid plan.
