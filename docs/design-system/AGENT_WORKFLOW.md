# UI workflow for agents

Mandatory for every screen (details: AGENTS.md "Design conformance" and "Design fidelity").

The only design reference is Figma V3.1 (file `7kPoFF8gwuCOJSOe2rkZzU`); AGENTS.md "The only design reference".

1. Find the screen in `registry/screens.json` (id, Flutter files) and take its V3.1 node from
   `v3.1/screen-node-map.json` (`screens.<id>.v31NodeId`). The `figma` link in `screens.json` predates V3.1.
2. Read the V3.1 frame with MCP (mind the quota, `MCP_SETUP.md`). No frame: record the gap, do not invent.
3. Screenshot the frame and the current screen ("before").
4. Check the tokens involved (`tokens.json`).
5. Find existing widgets (`registry/components.json`); extend, do not copy.
6. Check the API contract; no invented data, no dead controls.
7. Implement.
8. Check light and dark.
9. Check RU, KK, EN, a small phone and 200 % text.
10. `flutter analyze` and `flutter test`.
11. Capture real screenshots.
12. Compare with the Figma frame; list differences.
13. Fix and compare again (two rounds minimum).
14. Update the registry record (status only with evidence), then
    `python3 scripts/design_registry.py validate && python3 scripts/design_registry.py render`.
    `python3 scripts/design_registry.py apis --fill` fills empty `apis` fields from the code and reports drift.
