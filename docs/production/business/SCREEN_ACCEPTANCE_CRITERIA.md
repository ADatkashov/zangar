# Screen acceptance criteria

Merges the owner brief (2026-12-21) with AGENTS.md (design conformance + OTP rules). A screen moves up the ladder only with evidence.

| Level | Requirements |
|---|---|
| UI_IMPLEMENTED | Screen exists, navigable, no dead controls. |
| BACKEND_INTEGRATED | Real API data and actions, tenant isolation + roles tested server-side, loading/empty/error/retry states, offline handling, validation, RU/KK/EN strings. |
| DESIGN_VERIFIED (local) | Reference opened; real capture «before»; discrepancy list with severities; ≥ 2 compare rounds with «after» captures; deviations recorded with reason (missing API field = honest absence, never invented data or a dead control). |
| DEV_VERIFIED | All of the above plus: `flutter analyze --fatal-infos` + `flutter test` green, required CI green on the PR head, merged, DEV backend check via `dev-app-login-capture.yml` (no OTP in logs/artifacts), light/dark and RU/KK/EN checked, previous screens not regressed. |
| PRODUCTION_READY | DEV_VERIFIED plus every applicable production requirement: real (non-mock) integrations for call-through/invite/payments, device check, a11y pass, no open blockers in `BLOCKERS.md` touching the screen. |

Rules that always apply: OTP is 6 digits from the server challenge; KZ +7 default; commission is charged to the business per the monetization
model; Business never reads other tenants; Control/Client/Pro code untouched unless the screen requires it; new Flyway migration numbers are
checked against main first.

## Navigation (mandatory for every screen; owner requirement 2026-12-21)
A screen that matches its reference but navigates wrongly is **not complete**. Per screen verify and test: correct forward routes; Android system
Back/predictive-back and in-app back; iOS edge-swipe; no app exit from a nested screen (exit only at a root, per OS rules); Navigator stack correct
(no duplicate screens, no cycles); previous screen state kept (filters, scroll, tab); bottom-nav tab behaviour; push-notification and deep-link
entries land with a sensible back stack; sign-in returns to the original action; dialogs/bottom sheets close with Back; forms with unsaved changes
warn before leaving. Prefer central fixes (shell/router) over per-screen patches. Evidence: navigation widget tests + `docs/production/business/NAVIGATION_MAP.md`.
