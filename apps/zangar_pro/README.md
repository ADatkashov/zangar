# ZANGAR Pro (specialists)

Flutter app for masters of a Home Services partner. Real API only (`services/home-services`, `/api/v1/pro/**`); no mock data ships in the app.

- Sign-in: shared `packages/zangar_identity` (system browser, PKCE, client `zangar-pro`, redirect `zangar-pro://callback`). The account becomes a specialist only when Control links its Keycloak subject (`POST /api/v1/control/partners/{id}/specialists`); otherwise the app shows "account not linked".
- Jobs: list of assigned jobs, job screen with the next server-side step (accept, decline, depart, arrive, start, complete). The app never sets a status itself; a 409 reloads the server state.
- Design: `packages/zangar_design` (light/dark, RU/KK/EN). Brief scope screens PRO-001..005.

## Verified (local, Flutter 3.50.1)
`flutter analyze` clean, `flutter test` 12 tests: wire mapping, every state, typed errors, list/empty/error/not-linked states, full job walk, double tap sends once, decline confirmation, stale 409, KK/EN + dark + 200 % text on 320 px.

## Not done
Sign-in is not covered by a test (the shared SDK is tested in its package); no schedule/calendar, route/map, photos, estimate, extra work, history, stats, notifications (later phases; they need backend support first). No signed release APK: CI builds a DEV (debug-signed) APK artifact only.
