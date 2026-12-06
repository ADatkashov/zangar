# ZANGAR Control

Operator app (Flutter). First slice: sign in with the shared Identity SDK (client `zangar-control`, redirect `zangar-control://callback`, password + TOTP on the Identity side) and decide customer reports on Home Services (`GET /api/v1/control/disputes`, `POST /api/v1/control/disputes/{id}/resolve`). The server enforces the `control` role and the `zangar-control-api` audience; the app never decides a status itself and always reloads the list from the server.

Not yet: partner onboarding screen, specialist linking, review registry/moderation (no contract), audit views.
Tests: `flutter analyze --fatal-infos`, `flutter test`. CI: `.github/workflows/control-app.yml` (DEV APK artifact only; no secrets, no deployment).
