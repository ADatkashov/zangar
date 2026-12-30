# ZANGAR Product Design V3 — brief
Owner instruction, 2026-12-30. V3 is a new, better design, not a transfer of older references. Existing references,
Flutter screens, V2 prototypes and the 453 Figma frames are sources for functionality and flows only; V2 is a base
to improve on, not the ceiling. Success is measured by the quality and usability of the real apps, not frame count.

## Process (Figma first)
functionality analysis → UX problems → design in Figma → visual check of every screen from Figma → interactive
prototype → flow check → Flutter → compare real app with Figma → fix.

## Requirements
- Own ZANGAR identity, shared across the four apps, tuned per audience: Client (beautiful, emotional, simple super
  app), Business (company, orders, staff, schedule, analytics), Pro (fast, one-handed, few steps), Control (admin:
  tables, filters, analytics, moderation).
- Modern typography, photos and illustrations, considered palette and icons, spacing, low noise, clear navigation,
  motion and micro-interactions, light and dark, RU / KK / EN, accessibility (WCAG 2.2 AA), adaptive layouts.
- Several variants for key screens, compared against stated UX criteria; pick the best and record why.
- No wireframes as finals. Rework anything that looks primitive.
- Use existing APIs and functionality. Where better UX needs backend changes, document them; do not fake them.
- AGENTS.md security rules stand (6-digit OTP, backend data only, no dead controls).
- No new paid costs without the owner's approval. Beauty is not activated in Production.
- Old frames are kept as the coverage archive.
