# Contributing

- One owner at a time for Figma variables, the component library and `zangar_design`; record it in NEXT_TASK.md.
- New shared widget: add it to `zangar_design`, the catalog, `registry/components.json` and the Figma library.
- Renaming a file that the screen registry points to: update `registry/screens.json` (CI only warns for app paths).
- Checks before a PR:
  `python3 -m unittest test_design_tokens test_design_registry test_design_components` (in `scripts/`),
  `design_tokens.py generate --check`, `design_components.py validate`, `design_registry.py validate`,
  `flutter analyze --fatal-infos && flutter test` in `packages/zangar_design`.
- Hard-coded `Color(0x…)`, `TextStyle(` and numeric radii may not grow inside `zangar_design`
  (`registry/hardcode-baseline.json`); lower the baseline when you remove some.
