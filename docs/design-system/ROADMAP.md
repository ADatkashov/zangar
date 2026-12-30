# Not done yet

1. App screens as editable Figma frames: five Client frames and four samples exist. Work screen by screen from
   `registry/screens.json`, setting `figma.fileKey`/`nodeId` and `FIGMA_READY`.
2. Figma team library publishing, separate app files and Code Connect: not set up.
3. Wire the Business and Pro themes to the generated tokens. The values in `theme.business` and `theme.pro` mirror the
   app code (checked by each app's `theme_tokens_test.dart`).
4. Replace hard-coded styles in the apps (`python3 scripts/design_components.py report`).
5. Shared Flutter widgets for components that exist only in Figma (`dart: []` in the component registry).
6. Device checks: TalkBack, VoiceOver, iOS and web goldens.

## Figma screens (2026-12-30)
Frames on the app pages: Client 36, Business 41, Pro 30, Control 22 (one of them, database infrastructure, has no
registry ID; so has Client chat). Linked in `registry/screens.json`; statuses were not raised, because each frame had
one comparison pass by eye, not the two rounds `AGENTS.md` requires.
- No reference, so not built: Business marketing and permissions, Control Global Database, database monitoring and
  Observability, a Home Services company page, a standalone specialist profile.
- The other registry screens (state variants and secondary flows) are not built.
- Client Beauty frames are marked as concepts; recheck them after PR #1036.
- To decide: the Control finance reference shows platform commissions and payouts, while the Beauty documents say
  commission is 0% and Control moves no money.
- `10` to `13` build scripts were not re-run as saved; some exceed one `use_figma` call (see their headers).

