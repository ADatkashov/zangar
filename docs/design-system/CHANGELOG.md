# Changelog

## Unreleased (2026-12-31)

- `ZV31RequestCard` (`V3/RequestCard`) and `ZV31Logo` (`V3/Logo`), asked for by ZANGAR-BUSINESS for its Beauty screens.
- Android 13+: the native splash keeps the mark when the app is started by something other than the launcher.
- The accepted V3.1 logo (`V3.1/Logo` 149:980605): `ZangarMarkPainter` draws the flat Z and `ZangarLogo` follows the
  `V3/Logo` proportions; the Pro lockups and the Control splash show the mark. Android launcher icons (adaptive, dark,
  themed monochrome, PNG), notification icon and native splash of the four apps come from
  `scripts/design_android_brand.py`. iOS icons and store assets are unchanged.
- V3.1 components: `ZV31NavBar`, `ZV31AppBar`, `ZV31IconButton`, `ZV31ListRow`, `ZV31ListGroup`, `ZV31Icon`.
- V3.1 components: `ZV31StatusTag`, `ZV31Search`, `ZV31Segmented`, `ZV31Avatar`, `ZV31ServiceCard`, `ZV31OrderCard`,
  `ZV31PriceBar`. `zangarV31Theme` outlined buttons now use ink text and the control border.
- V3.1 components: `ZV31State` (empty, error, offline, no access), `ZV31Skeleton`, `ZV31StageBar`, `ZV31Dialog`,
  `ZV31SheetHeader`, `showZV31Sheet`; icons inbox, alert, wifi-off, lock.
- With `zHomeFollowsV31` set, `ZHomeColors.of` returns the colours of a V3.1 theme; `zHomeFontFamily` sets the family of `zHomeText`.
- `ZV31NavBar.work` (Business, Pro, Control tabs); icons calendar, team, store.
- Checkout fields draw no inner fill or outline under a theme with filled inputs.
- Under `zangarV31Theme`, `DomainSegmentedControl` is `V3/Segmented`, without icons; `ZV31Segmented` takes an optional `keyOf`.
- Under `zangarV31Theme`, error, offline and no-access `ZStateView`s are `V3/State` with an outlined retry.
- Under `zangarV31Theme`, empty `ZStateView`s are `V3/State/Empty` and `ZCard` takes the V3.1 radius.
- Under `zangarV31Theme`, `ZStatusBadge` is drawn as `V3/StatusTag`; `ZV31StatusTag` takes an optional `glyph`.
- Fix at large text: a `ZV31NavBar` label shrinks instead of breaking a word; the tab keeps a 48 px target.
- Readiness shows each screen's V3.1 node from `v3.1/screen-node-map.json`; CI checks the map against the registry.
- Fix at large text: `ZV31ServiceCard` rating wraps; a long `ZV31SectionHeader` action moves under the title.
  `test/v31_large_text_test.dart` runs the shared widgets at 320 dp, 200 % text, light and dark.
- Fix at large text: `ZV31ListRow.trailing` moves under the title when long; `ZCategoryTile` scales a title down
  instead of breaking a word. `ZV31Chip` ripple and fill show on a painted background.
- Fix: `ZV31OrderCard` moves a long price (or any price at large text) under the title instead of overflowing.
- `ZV31Banner`, `ZV31TimelineItem` and `ZV31Kpi`.
- `ZV31Rating`, `ZV31RatingInput` and the rest of the `V3/Icon/*` set in `ZV31Glyph`.
- `ZV31Menu`, `ZV31SidePanel` with `showZV31SidePanel`, and `ZV31TableCell`.
- `ZV31MasterRow`; `ZV31IconButton` gains the `tonal` and `onImage` styles.
- `ZV31ChoiceRow` (checkbox or radio), `ZV31DayChip`, `ZV31TimeSlot` and `ZV31Glyph.check`.
- `ZV31Input` (label, helper, error, picker mode, text area) and `ZV31ToggleRow`.
- `ZV31Button` (primary, secondary, tonal, text, danger; loading) and `ZV31ActionBar`.
- `ZV31Composer(soft: true)` and `ZV31Glyph.send` for the Client chat bar.
- `ZV31ChatBubble(style: ZV31BubbleStyle.soft)` for Client (`V3/ChatBubble` Style=Soft).
- `ZV31Chip`, `ZV31FilterChip`, `ZV31SummaryLine`.
- `ZV31ChatBubble`, `ZV31Composer`, `ZV31SectionHeader`.
- `ZV31SlideAction`, moved from the Pro app (same keys and semantics).
- Glyphs `wallet` and `clipboard` (Pro tab bar).
- `ZV31NavItem.key`, wrapped tab labels, `ZV31ListRow.destructive` / `.showChevron`, `ZV31ListGroup.dividers`.

## Tokens 1.2.0 (2026-12-31)

- Design V3.1 foundations, opt-in and not accepted: client and work colour and shape modes, the fourteen text styles,
  Golos Text (OFL), `zangarV31Theme`, `ZV31`.
- The owner allowed porting screens before acceptance; `design_readiness.py` shows `PORT_ALLOWED_UNACCEPTED`.

## 1.1.0 (2026-12-30, ZANGAR-FLUTTER-DS)
- Tokens: `semantic.breakpoint` (600, 840, 1200, 1600). No existing value changed; no app screen changed.
- `ZWindowClass`, `ZContentWidth`, `ZReducedMotion`, `ZLoadingState`, `ZPermissionDeniedState`, `ZSessionExpiredState`,
  `zTenge`. New, not used by any product screen yet.
- `ZShimmer` (preliminary), app drift warnings, component readiness and coordination documents.
- Date and time text (`zWeekdayShort`, `zDayMonth`, `zClock`) with CLDR words for ru, kk and en.
- Component showcase (`packages/zangar_design/example`) and its matrix tests.
- V3.1 readiness: `registry/readiness.json`, `registry/figma-v31.json`, `IMPLEMENTATION_READINESS.md`.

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
