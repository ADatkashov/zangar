# Visual tests

- `packages/zangar_design/test/catalog/catalog.dart`: the visual catalog of shared widgets.
- `catalog_golden_test.dart`: RU/KK/EN x light/dark x phone (360) and tablet (834); `gallery_golden_test.dart`.
- Run: `flutter test` with the Flutter version of `.github/workflows/design-package.yml`, on Linux.
- Never run `--update-goldens` just to make a test pass: open the failure images, confirm the change is intended.
- App screens: existing capture tests and `dev-app-login-capture.yml` (AGENTS.md).
