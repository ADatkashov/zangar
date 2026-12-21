# Business — screen master plan

Owner brief (2026-12-21): finish ZANGAR Business to Production Ready, one screen at a time
(reference → analysis → Flutter → backend → DB → integration → tests → visual check → CI → DEV).
Companion files: `SCREEN_STATUS_MATRIX.md` (all 68 references), `CURRENT_SCREEN.md`, `SCREEN_ACCEPTANCE_CRITERIA.md`,
`BLOCKERS.md`, `COMPLETED_SCREENS.md`. Source of truth for contracts and per-row notes stays
`docs/business/BUSINESS_IMPLEMENTATION_MATRIX.md`; visual evidence stays `design/verification/business/MATRIX.md`.

## Audited starting point (2026-12-21, `main` b9164dc)

- 68 owner references mapped (10 are not Business screens: dashboard variants 12/13, diptych 20, consumer catalog 57-62).
- Backend for all directions in the brief that have a reference already exists (Home Services API ≥ 1.62.0, 231 operations,
  Flyway V36): onboarding, orders lifecycle, assignment, decline reasons, reschedule, estimates, photos, disputes thread,
  services + gallery + stats, team + schedule + stats + invite, company profile, partner finance report.
- `apps/zangar_business`: `flutter analyze --fatal-infos` clean, `flutter test` 140 passed / 64 skipped (env-gated capture tests),
  Flutter 3.50.1 (CI version) — run locally this session.
- No screen is DEV_VERIFIED/PRODUCTION_READY by the rules in `SCREEN_ACCEPTANCE_CRITERIA.md`.
- Directions named in the brief **without an owner reference** (finance beyond the report, analytics, support, security, settings,
  Beauty management): only what already exists is tracked (see `BLOCKERS.md` §Scope); no new unreferenced designs are invented.

## Sequence (design-conformance debt first, by user value)

Each step is one PR (screen + any backend it needs). A step is closed only per `SCREEN_ACCEPTANCE_CRITERIA.md`.

| Order | Group | README refs | Why this order |
|---|---|---|---|
| 1 | Order detail (in progress) | 18 (file `11.19.34.jpeg`; design matrix calls it «23») | Core daily screen; design matrix lists unmatched blocks |
| 2 | Orders list + incoming + accept/decline sheets | 16, 17, 19, 23 | Entry to every order flow |
| 3 | Order execution: progress, estimate, reschedule, photo report | 24-27 | Same screen family as 1 |
| 4 | Order history, cancelled, disputes | 29-32 | Read-only, contracts closed |
| 5 | Home / today / notifications | 11, 14, 15 | Needs real revenue semantics (B12) |
| 6 | Services: list, wizard, details, edit, status | 33-46 | Large but stable |
| 7 | Team: list, add/invite, profile, schedule, stats, activity | 47-56, 65-68 | |
| 8 | Company profile hub + edit | 63, 64 | |
| 9 | Auth + onboarding | 01-10 | Visual sweep only; flow is integrated |
| 10 | Ref 28 «Complete order» | 28 | Blocked by owner decision D6 |

DEV verification of a finished screen uses the existing `dev-app-login-capture.yml` workflow only (AGENTS.md); it cannot be
dispatched from this sandbox without a green APK run on main and the protected `dev` environment.
