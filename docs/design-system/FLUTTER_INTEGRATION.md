# Flutter integration

| App | Theme | Source of values |
|---|---|---|
| Client | `zangarLightTheme(bundledFonts: true)` + `ZHomeColors` | core and `client` tokens |
| Pro | `proLightTheme()` / `proDarkTheme()` | `ZHomeColors` mapped onto `ZangarColors` (Design V2); `theme.pro` mirrors it |
| Business | `businessLightTheme()` / `businessDarkTheme()` | core tokens; accent overrides are literals in the app, `theme.business` mirrors them |
| Control | `zangarLightTheme()` / `zangarDarkTheme()` | core tokens |

Rules:
- Before writing a widget, look it up in `registry/components.json` and `lib/zangar_design.dart`.
- Colours: `ZangarColors.of(context)` / `ZHomeColors.of(context)`; spacing and radius: `ZSpace`, `ZToken*`.
- `tokens.g.dart` is generated; never edit it.
- Texts come from the app's localisation; shared widgets take strings as parameters.
