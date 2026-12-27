# Screen acceptance criteria (every Pro screen)

A screen reaches READY_FOR_OWNER_REVIEW only when all applicable items hold, with evidence recorded in `SCREEN_STATUS_MATRIX.md`:

1. The original reference JPEG/PNG was opened and its elements inventoried (composition, spacing, radii, colours, typography, buttons, badges, states); the first variant wins when references disagree.
2. Current implementation audited: what matches, what is missing, hard-coded data, mocks/TODOs, existing and missing APIs.
3. Real "before" and "after" renders at a comparable size (`test/support/shot.dart` harness or DEV capture workflow), compared side by side with the reference; at least two compare rounds; discrepancies listed as blocker / major / minor; every kept deviation justified. No invented similarity percentage.
4. Real backend data only. A reference element the API cannot supply gets an honest absence, never fabricated data or a dead control (Pro never sees consumer name/phone; no earnings/payouts in MVP).
5. Backend (when needed): REST API, validation, authorization (specialist, company, order assignment), allowed status transitions, idempotency, Flyway migration (check the next free version against main and open PRs), OpenAPI, audit. No duplicate APIs.
6. States: loading, empty, error with retry, offline, validation; no loss of typed data or captured photos when offline.
7. Light and dark; RU, KK, EN; 320 dp to large phones; 200 % text; semantics, touch targets, contrast.
8. Auth: +7 default; OTP is 6 digits taken from the Keycloak challenge (never 4); `DEV_TEST_LOGIN_CODE` only through `dev-app-login-capture.yml`.
9. Tests: unit/widget (backend unit/integration/contract/security when backend changes); nothing weakened; `flutter analyze` clean; mandatory CI green on the PR head.
10. Shared packages changed only additively; Client/Business/Control regressions run after any shared change.
11. DEV verification on a DEV backend that really contains the change; DEV APK only through the release gates.
12. Documentation updated (this folder, existing matrices, `NEXT_TASK.md`); external blockers in `BLOCKERS.md`.
13. **Navigation (mandatory, a screen with perfect visuals but wrong navigation is not done):** system Back / Android gesture / in-app back / iOS swipe-back return to the previous place and never close the app from a nested screen (exit only at the root, Home); the previous screen keeps its state, filters and scroll; no duplicate or cyclic routes; dialogs and sheets close with Back first; forms with typed data use `ProUnsavedGuard` (discard dialog); push/deep links open the right screen once, and are queued until sign-in; session expiry returns to sign-in without leftover routes. Each screen's entry in `NAVIGATION_MAP.md` is up to date and covered by `test/navigation_test.dart` or a screen test.

PRODUCTION_READY additionally requires every real external integration (SMS provider, push, maps hosting, storage lifecycle) and release-environment checks; DEV readiness is not PROD readiness.

## Process per section (2026-12-21)
Per-screen items 1-9 are met locally and committed separately. Item 9 CI, 11 DEV and 12 section documentation are evidenced once per section PR (CodeRabbit, required CI green on the head, merge, DEV check). A section PR may not be merged with any screen below VISUAL_VERIFIED unless the matrix says why.
