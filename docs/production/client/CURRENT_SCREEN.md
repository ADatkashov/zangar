# Current screen

**Screen 1 - Splash** (reference `design/home-services/client/WhatsApp Image 2026-12-12 at 11.09.51 (2).jpeg`, mapped to row 24 of the visual matrix). Status: **VISUAL_VERIFIED** (headless render compared with the reference in three rounds). Not DEV_VERIFIED, not ACCEPTED.

Why first: it is the first thing every launch shows (`SignInPhase.restoring`), it blocks nothing and needs no backend, so it validates the per-screen loop and the Flutter toolchain before screens with server work. Next in plan order: 2 Welcome onboarding (starts automatically once screen 1's PR is merged or its remaining gate is recorded as a blocker; no owner confirmation needed, per the amended brief).

## Done
- Reference inventoried; "before" captured with the existing harness (`test/design_shots_test.dart`, 400x800 dp @2x); discrepancy list in `design/verification/client/screen-01-splash/COMPARISON.md`.
- Backdrop rebuilt as `ZangarSplashBackdrop` (zangar_design, additive; `ZangarWaves.dark` used by dark sign-in/welcome is untouched), gem 148, wordmark 48 w800 with tracking, tagline 16 w400, loading dots at the reference pager-dot position.
- Loading state is real: three dots, lit dot travels; reduced-motion pins the middle dot (as in the reference). RU/KK/EN loading label added; tagline already localized.
- Tests: `test/splash_test.dart`; Client analyze clean, 315 passed / 24 skipped; zangar_design analyze clean, 62 passed.

## Remaining
1. DONE: PR #739 merged (squash d9ddbc9) with green required CI incl. emulator smoke; screen 1 had no separate DEV behaviour.
2. DEV APK only under release gates at the end of batch A; then DEV launch check (splash is only visible for the session-restore moment; DEV evidence = APK boot on DEV, there is no server behaviour to verify). Release gates for the DEV APK are in `NEXT_TASK.md`.
3. Owner acceptance on a real device; then Production status is a separate step (nothing external is needed for this screen).

## Kept deviations (reason)
- Pager dots are loading dots, not carousel dots: the splash is not a carousel, so static dots would imply navigation; the animation is the real loading state.
- Ribbons are drawn paths with glow, not the reference's painterly 3D light; no bundled artwork asset exists. The gem is the existing vector mark (flatter than the reference's glassy 3D render).
- Status bar and home indicator in the reference are device chrome, not app content.
- Wordmark uses the bundled Manrope with added tracking; the reference lettering is a wider geometric face that is not in the design system.


**Update 2026-12-21:** screens 2–4 VISUAL_VERIFIED locally (Batch A); navigation fix (Back closed the app on Orders/Profile tabs and root sign-in) done with `test/navigation_test.dart`. Next: Batch A PR, then screen 6+ (Batch B).

**Update 2026-12-22:** Batch B (6–11) VISUAL_VERIFIED locally, PR pending. Next: Batch C — screens 12–16 (checkout, confirmation, order placed).
