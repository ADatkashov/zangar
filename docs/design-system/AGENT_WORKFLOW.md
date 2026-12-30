# UI workflow for agents

Mandatory for every screen (details: AGENTS.md "Design conformance" and "Design fidelity").

1. Find the screen in `registry/screens.json`: references, Figma node, Flutter files.
2. Read the Figma frame with MCP if one exists (mind the quota, `MCP_SETUP.md`); otherwise open the reference image.
3. Screenshot the frame or reference and the current screen ("before").
4. Check the tokens involved (`tokens.json`).
5. Find existing widgets (`registry/components.json`); extend, do not copy.
6. Check the API contract; no invented data, no dead controls.
7. Implement.
8. Check light and dark.
9. Check RU, KK, EN, a small phone and 200 % text.
10. `flutter analyze` and `flutter test`.
11. Capture real screenshots.
12. Compare with the Figma frame or reference; list differences.
13. Fix and compare again (two rounds minimum).
14. Update the registry record (status only with evidence), then
    `python3 scripts/design_registry.py validate && python3 scripts/design_registry.py render`.
    `python3 scripts/design_registry.py apis --fill` fills empty `apis` fields from the code and reports drift.
