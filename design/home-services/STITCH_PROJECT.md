# Stitch project and tooling notes
- Project: `ZANGAR — Home Services Design System`, id `1020489410004847614` (private). URL: https://stitch.withgoogle.com/projects/1020489410004847614
- Design systems: A `assets/5895384604621138426`, B `assets/17611046447050749777`, C `assets/4851192946933448703`.
- Existing MVP project `16529255032409221974` and KUNDE projects are untouched.

## Timeout investigation (2026-12-05)
- Limit source: environment variable `MCP_TOOL_TIMEOUT=60000` is set in the session process (`env`), not in a repo file or `~/.claude.json` (no Stitch server entry there). Claude Code 2.1.337.
- Fix applied: environment `Default` now stores `MCP_TOOL_TIMEOUT=600000` (non-secret). It applies only when the session next starts or resumes; the running process still shows 60000. NOT yet verified to take effect.
- Stitch has a community SDK (`google-labs-code/stitch-sdk`, default request timeout 300000 ms) but it needs a Stitch API key; none is configured here, so it was not used.
- `list_screens` empty: reported publicly as a sync delay until the project is opened in a browser (https://discuss.ai.google.dev/t/list-screens-returns-empty-after-generate-screen-from-text-until-project-is-opened-in-browser/123348). Here `list_screens` stayed `{}` for 25+ minutes while `get_screen` by id works. No authorized browser tool is available in this session.
- What works: `modelId=GEMINI_3_5_FLASH_LITE` with a short prompt (one screen, sequential) returned in time for C home; the same for B returned text but WITHOUT the screen object/id (screen exists, id unknown); other B attempts timed out.
- Rule used: never repeat a generation blindly; record every call in SCREEN_REGISTRY.md.

## Update: timeout fix VERIFIED
After the environment variable was saved and the session restarted, `echo $MCP_TOOL_TIMEOUT` = 600000 and long generations (full-quality B home, edit_screens) returned in time. `list_screens` still returns `{}`; screen ids come from each generate/edit response (record them immediately; edits create a NEW screen id).
