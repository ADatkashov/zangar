# Component library

Figma file `7kPoFF8gwuCOJSOe2rkZzU`. The library lives on the pages `00 — Foundations`, `00 — Components` and
`00 — Patterns`; app pages are listed in `FIGMA_SETUP.md`.
Registry: `registry/components.json`. It is a hand-maintained Figma-to-Dart map that replaces Figma Code Connect,
which is not set up.

## Contents (built 2026-12-29, variables updated 2026-12-30)
- 186 variables (one per token; Semantic, Theme and Component with Light and Dark modes), 12 text styles, 2 elevation styles.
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
- Components render in Light or Dark by the variable mode of the frame (`FIGMA_SETUP.md`). Dark was checked on the
  sample screens, a selection of components and the Client screens, not on every variant.
- Components are bound to the core Semantic colours. Client, Pro and Business palettes exist as Theme variables but
  components have no per-app variants. The screen helpers rebind instances to the app theme.
- The library is not published: other files cannot consume these components.
- Manrope has no Kazakh letters or tenge sign. Build scripts set those characters to Inter; after editing such a
  heading or overriding a text property, check it and set Inter by hand.
- Widths are fixed for a 375 dp phone; breakpoints are documented, not tokenised.

## Rebuild
Scripts for `use_figma` are in `design/figma/build/`. Variables first
(`python3 scripts/design_tokens.py figma-script`), then `01`, `02` (standalone), then `03` to `06` in order, each as
`const PAGE = '00 — Components';` + `lib.js` + the file, then `07` (standalone). A section that already exists is skipped;
delete it to rebuild (the colour sections of `02` are replaced on every run). `01` creates the
pages and sections and keeps existing ones. A rebuild assigns new node IDs: update the registry.
The files `01` to `07` include the fixes applied after the first run and the new page names; they are syntax-checked
but not re-run as saved.

`08-screens-lib.js` and `09-client-home.js` ran on 2026-12-30 (see `FIGMA_SETUP.md`). Layout fixes from the screenshot
comparison were applied to the frames and then copied into the files; the files were not re-run after that.
