# Design review (running)
Scope reviewed so far: C-A1, C-B1, C-C1, HS-007 (v1,v2), HS-014 (v1,v2). HS-002 not yet inspected.

## Defects found and fixed through Stitch iterations
- HS-007 v1: app bar title said "Категории" (wrong context); rating "(128 отзывов)" wrapped; provider text "ZANGAR Home Services, Алматы" is not a master; content cut. FIXED in v2 (title removed, one-line rating, text removed).
- HS-014 v1: web footer "© 2024 ZANGAR Home Services, Almaty" + legal links on a mobile screen; duplicate "Изменить"; redundant "100%". FIXED in v2.
## Open items
- HS-007 v2: Stitch screenshot is cut at 1768 px, so warranty + reviews (requested) are unverified in the PNG; verify in the Stitch canvas/HTML.
- Rating 4.9 / 128 reviews, warranty, "Что входит / Оплачивается отдельно" lists: the backend service model has no ratings, reviews or warranty fields (see BACKEND_CAPABILITY_MATRIX.md). These must be labelled Future Scope or removed before implementation.
- C-A1/C-B1 show an active-order strip with "Мастер в пути / ETA": no tracking in backend (Future Scope).
- C-C1: palette drifted (amber on black instead of brass on petrol), Stitch added an unrequested "Чат" tab and gradient overlays.
- Contrast ratios are NOT yet measured (only visual impression). WCAG report pending.
- RU only so far; KK/EN long-string checks pending.
- Dark mode for the chosen concept not generated.
