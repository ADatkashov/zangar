# ZANGAR Home Services: UI/UX design (Google Stitch)
Status: **IN PROGRESS** (2026-12-05). See SCREEN_REGISTRY.md for exactly what exists; STITCH_PROJECT.md for tooling; concepts/COMPARISON.md for the concept decision (A chosen); design-review/REVIEW.md; BACKEND_CAPABILITY_MATRIX.md.
Stitch project: https://stitch.withgoogle.com/projects/1020489410004847614
Design-only: no Flutter/backend/Identity/Terraform changes. Stitch HTML is reference only.

## Contents (what actually exists, 2026-12-05)
- `concepts/` — concept A/B/C home screens + COMPARISON.md (A chosen).
- `client/light/` — 20 PNG files (HS-001, 002–008, 010, 012/013, 014–017, 019–023, 025); `client/future/` — HS-009, 011, 018, 026, 027, 028 and FUT-01…03, all labelled Future/Backend Required; `client/dark/` — only HS-019 (dark).
- `pro/` — PRO-001, 003, 004. `business/` — BIZ-001. `control/` — CTRL-001 (desktop).
- `design-system/` — TOKENS.md (colour with computed contrast, typography, spacing, radius, elevation, motion, light/dark, a11y, Flutter mapping proposal), COMPONENTS.md.
- `user-flows/FLOWS.md`, `design-review/REVIEW.md` (25 rounds, open defects), `design-review/ACCESSIBILITY.md`, `BACKEND_CAPABILITY_MATRIX.md`, `SCREEN_REGISTRY.md` (Stitch IDs, statuses).
- Stored per screen: PNG only. HTML references are NOT stored in Git (inline download exceeds tool limits); Stitch file ids are in the registry.

## Not done (explicit)
Future-scope screens: estimate, extra work, price approval, before/after photos, dispute, payment, reschedule, master replacement. Dark mode for all screens except HS-019. Pro: request detail, decline confirmation, profile; Business: all but the overview; Control: everything except CTRL-001. Empty/error/offline states, KK/EN, screen-reader and 200 percent text-scale checks. Design-system board inside Stitch. Owner approval of tokens and of the Business scope.

## Known tooling limits
`list_screens` returns empty (IDs tracked in the registry); Stitch repeatedly falls back to serif fonts, invents data (names, environments, ratings) and produces unreliable icons; each new design system needs `update_design_system` before use; image sub-assets create extra project screens.
