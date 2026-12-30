# Figma workspace

File: [ZANGAR — Design System](https://www.figma.com/design/7kPoFF8gwuCOJSOe2rkZzU) (team on the Professional plan,
Full seat, since 2026-12-30).

## Pages

| Page | Page id | Sections (ids) |
|---|---|---|
| 00 — Foundations | 0:1 | colour (light, dark, app themes), type, spacing, motion |
| 00 — Components | 3:2 | component sets |
| 00 — Patterns | 3:3 | four sample screens |
| 01 — Client | 32:1478 | Home Services 32:1479, Beauty 32:1480, Platform 32:1481 |
| 02 — Business | 32:1482 | Home Services 32:1483, Beauty 32:1484, Platform 32:1485 |
| 03 — Pro | 32:1486 | Home Services 32:1487, Beauty 32:1488, Platform 32:1489 |
| 04 — Control | 32:1490 | Home Services 32:1491, Beauty 32:1492, Platform 32:1493 |
| 05 — Brand & Assets | 32:1494 | Logo 32:1495, Imagery 32:1496, App icons 32:1497 (empty) |
| 06 — Prototypes | 32:1498 | empty |
| 99 — Archive | 32:1499 | empty |

Screens built (01 — Client, Home Services): CL-HS-001 `33:352`, CL-HS-002 `33:479`, CL-HS-003 `34:390`,
CL-HS-004 `34:504`, CL-HS-007 `34:674`. They use photo placeholders and fictional data, and are not owner-approved.
`registry/screens.json` does not link to them yet.

## Run the scripts

Scripts run through the Figma MCP tool `use_figma` with the file key above. The tool takes code as text (at most
50000 characters) and cannot import files.

1. Variables: run `python3 scripts/design_tokens.py figma-script` and pass its whole output as the code. It is safe to
   repeat. It writes Light and Dark modes.
2. Check: run `design/figma/export-tokens.js` in `use_figma`, save the result as
   `docs/design-system/registry/figma-variables.json`, then
   `python3 scripts/design_tokens.py compare docs/design-system/registry/figma-variables.json`. Commit the file:
   `design_tokens.py validate` (also in CI) warns when `tokens.json` differs from it. CI cannot read Figma, so an edit
   made only in Figma shows up after the next export (last export 2026-12-30: 186 of 186 match).
3. Screens: one code string made of `const PAGE_ID = '…', SECTION_ID = '…';`, then
   `design/figma/build/08-screens-lib.js`, then the screen script (example: `09-client-home.js`). Usage notes are at
   the top of `08-screens-lib.js`. A frame with the same name is replaced.
4. Library rebuild: see `COMPONENT_LIBRARY.md`.

## Dark mode

Semantic, Theme and Component collections each have Light and Dark modes. To show a frame in dark, set the Dark mode
of all three collections on it (`setMode(frame, 'Dark')` in the screen helpers, or the variable mode menu in Figma).

## Not done

Publishing the file as a team library, separate app files and Code Connect are not set up.

Checked 2026-12-30 (Professional plan, Full seat, component set `5:225`):
- Team library: the plan allows publishing
  ([help](https://help.figma.com/hc/en-us/articles/360025508373-Publish-a-library)), but the components are
  `UNPUBLISHED`. A person publishes from the Figma editor; no MCP tool does it.
- Code Connect over MCP: `get_code_connect_map` returns `{}`; `add_code_connect_map` (label Flutter) fails with "Code
  connections can only be made in libraries that are in Organization or Enterprise plans."
- Code Connect UI/CLI: Figma documents them for Professional
  ([help](https://help.figma.com/hc/en-us/articles/23920389749655-Code-Connect)); not tried (needs a published library,
  and a personal access token for the CLI). There is no Flutter parser; only framework-agnostic template files apply.
