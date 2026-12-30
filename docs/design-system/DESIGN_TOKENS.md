# Design tokens

File: `packages/zangar_design/tokens/tokens.json`. Layers:

| Layer | Example | May reference |
|---|---|---|
| primitive | `primitive.color.indigo.650`, `primitive.space.16` | literals only |
| semantic | `semantic.color.primary` (`light`, `dark`), `semantic.spacing.md` | primitive |
| theme | `theme.client.color.accent`, `theme.pro.color.primary` | primitive |
| component | `component.button.height`, `component.card.border` | semantic or a number |

`theme.pro` and `theme.business` override a subset of the semantic colours; `theme.client` is the Client screen set
(`ZHomeColors`). Control uses the semantic set unchanged.

## Change a token
1. Edit `tokens.json`; raise `version` (patch: value; minor: added; major: removed or renamed).
2. A removed or renamed token needs an entry in `deprecated`: `{"old.name": {"replacement": "new.name"}}`.
3. `python3 scripts/design_tokens.py generate` (writes `tokens.g.dart` and `tokens.lock.json`).
4. `flutter test` in `packages/zangar_design`; review golden differences before regenerating them.
5. Add a line to `CHANGELOG.md`.

## Commands
`validate`, `generate [--check]`, `diff --base origin/main`, `figma-script`, `compare export.json`
(see `python3 scripts/design_tokens.py --help`).

## Figma plan limits
The Variables REST API is Enterprise only, so sync goes through the MCP `use_figma` tool (Plugin API).
Starter allows one mode per collection: dark values live in `... / Dark` collections with the same names. On a plan
with modes, re-running the sync adds a Dark mode to the main collections; delete the then-unused `/ Dark` ones.

## Not covered by tokens yet
Business palette (`BizColors`), Pro illustration palette and one-off colours in the apps; typography (defined in
`theme.dart`); shadows and breakpoints (documented in Figma Foundations).
