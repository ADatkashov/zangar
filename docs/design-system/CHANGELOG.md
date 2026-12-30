# Changelog

## Unreleased (2026-12-30)
- Figma: real Light and Dark variable modes (the `... / Dark` collections are removed); Pro and Business colours synced.
- Figma: app pages and direction sections; page names of the design system start with `00 — `.
- Figma: screen helpers and five Client Home Services frames.

## 1.0.0 (2026-12-29)
- Token snapshot (186 tokens) taken from the values already in the apps; no visual change.
  Pro and Business values follow Design V2 from PR #1032; the Figma Pro and Business modes still hold the
  earlier colours (MCP call limit).
- Figma file with variables, styles and a component library; component and screen registries.
- Catalog goldens, accessibility tests, token and registry checks in CI.
- Fixed two touch targets below 48 dp (`ZSummaryRow`, `ZSectionHeader`).
