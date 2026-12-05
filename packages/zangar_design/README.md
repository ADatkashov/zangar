# zangar_design

Shared Flutter design system for the four ZANGAR apps (Client, Pro, Business, Control).

- Source of truth for values: `design/home-services/design-system/TOKENS.md` (Concept A, Stitch design systems light `assets/5895384604621138426`, dark `assets/400811628417994288`).
- `ZangarColors` (ThemeExtension): light and dark palettes, status pairs. `zangarLightTheme()` / `zangarDarkTheme()`.
- Components: `ZCard`, `ZStatusBadge` (icon + text, never colour only), `ZSkeleton`, `ZStateView` / `ZEmptyState` / `ZErrorState` / `ZOfflineState`.
- Fonts: Manrope (headings) and Inter (body), bundled variable fonts under SIL OFL 1.1 (licence files in `fonts/`). Manrope lacks the Kazakh letters (ә ғ қ ң ұ) and the tenge sign, so Inter is always the fallback.

## Verified (tests in this package)
- WCAG AA (4.5:1) for every text/background token pair in light and dark (computed from the token hex values, `test/contrast_test.dart`). This is NOT a measurement of rendered pixels.
- Theme wiring, 48 dp touch target, 12 dp radius, status badge semantics and no overflow at 200 % text scale with long Russian/Kazakh strings.
- Golden images of a component gallery in light and dark (`test/goldens`, regenerate with `flutter test --update-goldens`; goldens are Linux-rendered, CI runs on Linux).

## Not done yet
Dark status pairs other than the Stitch-generated ones are proposals (owner approval pending); no calendar/time-picker, timeline, bottom-sheet or map components yet; the apps still use their own copies until migrated (client migration is a separate PR); no web/iOS golden baselines.
