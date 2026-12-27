# Screen 11 — Favorites (ref `11.09.51.jpeg`) — headless render
Rounds: 1 compare, no code change (composition, cards, hearts, spacing already match within ~6 dp; the remaining offset is the shared `ZCheckoutHeader`, deliberately not changed to avoid regressions on checkout/other screens).
Kept deviations (honest absence): tabs «Мастера (5)» and «Скидки (8)» are not shown — the API has only favourite services (no masters/discount favourites); single «Услуги (N)» tab with the real count; placeholder tile instead of stock photos when the server sends no photo; reference bottom nav shows 5 items incl. «Уведомления» (inconsistent with the first variant: 4 tabs wins).
Guest: opening Favorites as a guest asks to sign in and resumes the original action (guest_test).
Status: VISUAL_VERIFIED (headless; one compare round — second round is not applicable without code change).

## Second-round audit (2026-12-22, independent)
Capture: harness P8 (`round2-22-current.png`, `round2-22-reference-vs-current.png`). Card rows, hearts, price/rating line match; kept deviations: single «Услуги (N)» tab (no masters/discount favourites in the API), header lower/larger than the ref (shared ZCheckoutHeader, see round 1), no bottom navigation because Favorites is a pushed route (the ref's 5-item nav with «Уведомления» contradicts the first variant, 4 tabs wins; adding the shell nav to a pushed route would need shell changes outside this scope), placeholder tiles instead of stock photos. No blocker/major. No code change. Rounds total: 2.
