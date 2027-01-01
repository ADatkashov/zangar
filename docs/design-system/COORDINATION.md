# Design system coordination (maintained by ZANGAR-FLUTTER-DS)

## Who depends on whom

| Agent | Gives ZANGAR-FLUTTER-DS | Gets from it |
|---|---|---|
| ZANGAR-FIGMA | accepted V3.1 blocks with a committed record, token and component changes | component mapping, deviations, drift reports |
| ZANGAR-CLIENT, -BUSINESS, -PRO, -CONTROL | component requests, fixes of [APPS_AUDIT.md](APPS_AUDIT.md) P1, ported screens for review | tokens, themes, shared widgets, port instructions, readiness gates |
| ZANGAR-BEAUTY | Beauty screens and states that need shared widgets | direction-neutral widgets; Beauty business widgets stay in Beauty modules |
| ZANGAR-QA | failures found on devices and in E2E | showcase matrix, goldens |
| ZANGAR-CICD | workflow review | see open requests below |

Open requests to other agents:

- ZANGAR-CICD: run `design_components.py drift` on pull requests that touch `apps/*/lib` (today it runs only when
  design files change).
- ZANGAR-BUSINESS: Saturday in Kazakh is `сн`/`Сн` in Business (its test expects it) and `сб` in CLDR and Client.
  Keep it or move to the shared `сб` when you adopt `zWeekdayShort`.
- App agents: the P1 items in APPS_AUDIT.md.
- App agents: Sunday in Kazakh is `Жс`, the Unicode CLDR value (`intl`, `flutter_localizations`), not `Жк`: Pro
  (`strings.dart` `weekdaysKk`), Control (`catalog.dart` `wdSun`), Business (`common.dart` `wd7`). ZANGAR-FLUTTER-DS
  chose CLDR on 2026-12-31 at the orchestrator's suggestion; the owner can override.

## Porting V3.1 (allowed from 2026-12-31, design not accepted)

```dart
Theme(
  data: zangarV31Theme(ZV31Family.client, Theme.of(context).brightness), // Business, Pro, Control: ZV31Family.work
  child: ...,
)
```

- Colours beyond `ColorScheme` and radii: `ZV31.of(context)`; text: `Theme.of(context).textTheme` or `ZV31Text`.
  Orange text uses `accentText`, never `accent`.
- Do not hard-code colours, styles or radii; ask here for a missing shared widget.
- Record each ported screen's V3.1 node in `registry/readiness.json`; compare with the frame as AGENTS.md requires.
- Built (`zangar_design.dart`): `ZV31NavBar` (tabs; `.work` for Business, Pro, Control), `ZV31AppBar.root` / `.back`,
  `ZV31IconButton`, `ZV31Button`, `ZV31ActionBar`, `ZV31Input`, `ZV31ToggleRow`, `ZV31ChoiceRow`, `ZV31MasterRow`,
  `ZV31DayChip`, `ZV31TimeSlot`, `ZV31Chip`, `ZV31FilterChip`, `ZV31SectionHeader`, `ZV31SummaryLine`, `ZV31ListRow`,
  `ZV31ListGroup`, `ZV31Icon` (the `V3/Icon/*` set), `ZV31StatusTag`, `ZV31Search`, `ZV31Segmented`, `ZV31Avatar`,
  `ZV31Rating`, `ZV31RatingInput`, `ZV31ServiceCard`, `ZV31OrderCard`, `ZV31PriceBar`, `ZV31ChatBubble`,
  `ZV31Composer`, `ZV31SlideAction`, `ZV31Menu`, `ZV31SidePanel`, `ZV31TableCell`, `ZV31State`, `ZV31Skeleton`,
  `ZV31StageBar`, `ZV31Banner`, `ZV31TimelineItem`, `ZV31Kpi`, `ZV31Dialog`, `ZV31SheetHeader`, `showZV31Sheet`. Not yet: the Home app bar (the logo is not
  approved).
- Requested and open: order hub pieces, accept-and-assign sheet, schedule columns, form step header, comment box,
  photo attach.
- Kazakh: Manrope lacks ӘҒҚҢҰ and ₸. V3.1 styles use Golos Text, which has them. The V1/V2 theme falls back to Inter;
  an app passes `bundledFonts: true` and adds `fontFamilyFallback: ['packages/zangar_design/Inter']` to any style of
  its own that names Manrope.
- Without a photo `ZV31ServiceCard` shows a plain tile, without a rating no stars: apps pass only real data.
- Deviations: icons are drawn from the Figma SVG path data (no SVG dependency); the tab bar shadow is the client ink
  at 7 % in every mode.

## Local copies of shared widgets (checked 2027-01-01)

These app widgets use no shared `ZV31*` widget although one exists. The owning app moves them when it next touches the
screen; `docs/design-system` does not edit app folders.

| App | Local widget (file) | Shared |
| --- | --- | --- |
| Control | `V31Chip` (`ui/catalog/catalog_v31.dart`, `ui/finance_v31.dart`, `ui/review_v31_parts.dart`), `PChip` (`ui/people_v31.dart`) | `ZV31Chip`, `ZV31StatusTag` |
| Control | `V31Kpi` (`ui/finance_v31.dart`), `PKpi` (`ui/people_v31.dart`), `KpiTile` (`ui/kpi_tiles.dart`) | `ZV31Kpi` |
| Control | `V31Banner`, `V31TimelineItem`, `V31ListRow` | `ZV31Banner`, `ZV31TimelineItem`, `ZV31ListRow` |
| Client | `V31SectionHeader`, `V31Rating` (`home/v31_widgets.dart`), `_Stars` (`orders/review_screen.dart`) | `ZV31SectionHeader`, `ZV31Rating`, `ZV31RatingInput` |
| Client | `_Timeline` (`orders/order_history_screen.dart`) | kept: needs a subtitle the component does not have |
| Pro | `SlideAction` (`ui/slide_action.dart`) | `ZV31SlideAction` |
| Business | `BizBanner` (`ui/biz_states.dart`) | `ZV31Banner` |

## Requesting a shared component

Add a row here in your pull request (or to an issue). A widget belongs in `zangar_design` when two apps or two business
directions need it and it carries no domain rules. Do not copy a shared widget under another name. ZANGAR-FLUTTER-DS
answers with: reuse, extend, build, or keep in your module.

| # | From | Component | State |
|---|---|---|---|
| R1 | apps audit | unsaved-changes guard (four copies) | proposed; needs the four app agents' agreement |
| R2 | apps audit | status pill (about ten variants) | waits for accepted V3.1 StatusTag |
| R3 | apps audit | date and time formats | built: `zWeekdayShort`, `zDayMonth`, `zClock` (additive); app adoption is each app agent's choice |
| R4 | apps audit | avatar, rating | waits for accepted V3.1 |

## Versions

| Tokens | Date | Change |
|---|---|---|
| 1.0.0 | 2026-12-29 | snapshot of the values in the apps |
| 1.1.0 | 2026-12-30 | breakpoints; additive |
| 1.2.0 | 2026-12-31 | V3.1 colour, shape and type tokens (not accepted); additive |

A removed or renamed token needs a `deprecated` entry and a major version (CI). A widget to be replaced gets
`@Deprecated` with the replacement, which the apps' analyzer reports. Details: [CHANGELOG.md](CHANGELOG.md).

## 4 apps x 3 languages x 2 themes

Shared widgets: all 24 cells pass the showcase matrix (overflow at 8 viewports and 100-200 % text, tap targets, labels,
contrast) using each app's **token layer**, not its own component theme.

The apps' own screens, by what their tests loop over (read from the test files, 2026-12-30):

| App | ru/kk/en light | ru/kk/en dark | Not covered |
|---|---|---|---|
| Client | purchase path at 100-200 %, 360x800 (`text_scale_overflow_test`) | tap targets and labels in light and dark (`a11y_guidelines_test`, not per language) | dark overflow per language |
| Business | — | 320 dp at 200 % on main screens (`i18n_theme_audit_test`) | light overflow per language |
| Pro | layout sweep over sizes and text scales (`layout_sweep_test`) | same | devices |
| Control | — | — | no language x theme test |

## Deviations from the accepted design

No V3.1 block is accepted, so nothing is judged against an accepted design. Current screens follow V2 or older references; their differences are
in the implementation matrices, not here. After acceptance each row is: screen, element, difference, reason, owner.
