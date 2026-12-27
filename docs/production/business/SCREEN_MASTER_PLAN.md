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

**Delivery process (owner change, 2026-12-21):** work is still strictly one screen at a time, but PRs are per *functional section*
(5-10 related screens), not per screen.

- Per screen: reference → before capture → implement (Flutter + backend/DB/API if needed) → ≥2 compare rounds → local
  `flutter analyze --fatal-infos` + relevant tests (+ the complexity gate: `python3 -c` with `scripts/complexity_quality.measure` against `origin/main`) →
  **one commit per screen** → update `SCREEN_STATUS_MATRIX.md` / `CURRENT_SCREEN.md`. No CI run, no APK per screen.
- Per section: sync with `main` (merge, never force-push), check other agents' open PRs and Flyway numbers, run full local checks, open one PR,
  pass CodeRabbit + required CI, merge (squash) per AGENTS.md when green, then DEV check via `dev-app-login-capture.yml` (DEV APK only per release gates).
- Security, shared-API and database changes go in separate small PRs. Required CI checks are never weakened.
- Sections = the table below; the working PR for section A is #740.

Each step is closed only per `SCREEN_ACCEPTANCE_CRITERIA.md`.

| Order | Section (one PR) | README refs | Why this order |
|---|---|---|---|
| A | Orders (PR #740) | 18 (file `11.19.34.jpeg`; design matrix «23»), 16, 17, 19, 23, 24-27, 29-32 | Core daily flow; 18 done locally, next 16 → 17 → 19 → 23 → 24… |
| B | Home / today / notifications | 11, 14, 15 | Needs real revenue semantics (B12) |
| C | Services: list, wizard, details, edit, status | 33-46 | Large but stable |
| D | Team: list, add/invite, profile, schedule, stats, activity | 47-56, 65-68 | |
| E | Company profile hub + edit | 63, 64 | |
| F | Auth + onboarding | 01-10 | Visual sweep only; flow is integrated |
| G | Ref 28 «Complete order» | 28 | Blocked by owner decision D6 |

DEV verification of a finished screen uses the existing `dev-app-login-capture.yml` workflow only (AGENTS.md); it cannot be
dispatched from this sandbox without a green APK run on main and the protected `dev` environment.
