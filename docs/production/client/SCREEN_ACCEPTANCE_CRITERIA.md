# Screen acceptance criteria (every Client screen)

A screen reaches READY_FOR_OWNER_REVIEW only when all applicable items hold, with evidence recorded in `SCREEN_STATUS_MATRIX.md`:

1. The original reference JPEG/PNG was opened and its elements inventoried (composition, spacing, radii, colours, typography, buttons, badges, states); chosen variant recorded when several exist.
2. Current implementation audited: what matches, what is missing, hard-coded data, mocks/TODOs, existing and missing APIs.
3. A real "before" and "after" render at a comparable size, compared side by side with the reference; at least two compare rounds; discrepancies listed with severity (blocker / major / minor); every kept deviation justified (system limit, accessibility, agreed functional change, real data). No invented similarity percentage.
4. Real backend data only. A reference element the API cannot supply gets an honest absence, never fabricated data or a dead control.
5. Backend (if needed): REST API, validation, authorization and per-user isolation, transactions/idempotency, Flyway migration, indexes/constraints, OpenAPI, audit/events; no duplicate APIs. If not needed, the matrix says so.
6. States: loading, empty, error with retry, offline, input validation.
7. Light and dark themes; RU, KK, EN; responsive (320 dp to large phones, 200% text); accessibility (semantics, touch targets, contrast, reduced motion).
8. Auth: guest-first. Protected actions request sign-in and return to the original action. Phone +7 default, OTP is 6 digits from the Keycloak challenge (never 4, never hard-coded; `DEV_TEST_LOGIN_CODE` only through the existing workflow).
9. Tests: unit/widget (and backend unit/integration/contract/security where backend changes); existing tests are never removed or weakened; `flutter analyze --fatal-infos` clean; mandatory CI green on the PR head.
10. Shared components changed only additively or with regression checks of previously accepted screens.
11. DEV verification on a DEV backend that really contains the migrations; DEV APK only after the release gates.
12. Documentation updated (this folder, existing matrices, `NEXT_TASK.md`); external blockers listed in `BLOCKERS.md`.

Status ladder: ... -> VISUAL_VERIFIED (item 3) -> TESTED (9) -> DEV_VERIFIED (11) -> READY_FOR_OWNER_REVIEW (all) -> ACCEPTED (owner) -> PRODUCTION_READY (only with every real external integration and release-environment check; DEV readiness is not PROD readiness).


## Navigation (mandatory for every screen — added 2026-12-21)
A screen that matches the reference but has wrong navigation is NOT complete. Per screen verify and cover with an automated test where applicable (see `NAVIGATION_MAP.md`, `test/navigation_test.dart`):
- system Back / gesture never closes the app on a nested screen (exit only at the Home root); in-app back button; iOS swipe-back not disabled;
- correct stack: no duplicate screens, no cyclic transitions; dialogs/sheets close first;
- previous screen state, filters and scroll position preserved on return;
- bottom navigation, push/deep-link entry, and post-authorization return to the original action;
- unsaved-changes warning when leaving a form with edits.
