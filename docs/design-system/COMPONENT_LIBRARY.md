# Component library

Figma file `7kPoFF8gwuCOJSOe2rkZzU` (in drafts). Pages: Foundations, Components, Patterns.
Registry: `registry/components.json`. It is a hand-maintained Figma-to-Dart map that replaces Figma Code Connect,
which the current plan does not include.

## Contents (built 2026-12-29)
- 259 variables, 12 text styles, 2 elevation styles.
- 74 components: 61 component sets (278 variants) and 13 single components, plus 38 icon components.
- Sections on Components: Icons, Actions, Inputs, Selection controls, Feedback, Navigation, Overlays, Data display,
  Scheduling, Domain, States.
- Patterns: four sample screens composed of library instances. They are illustrations, not approved screen designs.
- All sample content is fictional.

## Registry entry
`name` (stable, equals the Figma name), `category`, `figmaNodeId` (null: not built in Figma), `variants`
(1: single component), `dart` (existing symbols only; empty: no Flutter widget yet), `apps` (intended use, not
verified usage), `notes`. Check with `python3 scripts/design_components.py validate`.
A `dart` link means the closest widget, not verified visual parity.

## Limits
- Starter plan: one mode per collection, so dark values are in `... / Dark` collections and components render light only.
  Switching a frame to dark is not possible in this file.
- Components are bound to the core Semantic colours. Client, Pro and Business palettes exist as Theme variables but
  components have no per-app variants.
- No library publishing: other files cannot consume these components.
- Manrope has no Kazakh letters or tenge sign. Build scripts set those characters to Inter; after editing such a
  heading or overriding a text property, check it and set Inter by hand.
- Widths are fixed for a 375 dp phone; breakpoints are documented, not tokenised.

## Rebuild
Scripts for `use_figma` are in `design/figma/build/`. Variables first
(`python3 scripts/design_tokens.py figma-script`), then `01`, `02` (standalone), then `03` to `06` in order, each as
`const PAGE = 'Components';` + `lib.js` + the file, then `07` (standalone). A section that already exists is skipped;
delete it to rebuild. A rebuild assigns new node IDs: update the registry.
The files include the fixes applied after the first run and have been syntax-checked but not re-run as saved.

`08-screens-lib.js` and `09-client-home.js` (Client Home Services screens CL-HS-001, 002, 003, 004, 007) have never
run: the MCP call limit was reached first. They are syntax-checked only; no screen from them exists in Figma.
