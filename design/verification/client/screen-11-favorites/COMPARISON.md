# Screen 11 — Favorites (ref `11.09.51.jpeg`) — headless render
Rounds: 1 compare, no code change (composition, cards, hearts, spacing already match within ~6 dp; the remaining offset is the shared `ZCheckoutHeader`, deliberately not changed to avoid regressions on checkout/other screens).
Kept deviations (honest absence): tabs «Мастера (5)» and «Скидки (8)» are not shown — the API has only favourite services (no masters/discount favourites); single «Услуги (N)» tab with the real count; placeholder tile instead of stock photos when the server sends no photo; reference bottom nav shows 5 items incl. «Уведомления» (inconsistent with the first variant: 4 tabs wins).
Guest: opening Favorites as a guest asks to sign in and resumes the original action (guest_test).
Status: VISUAL_VERIFIED (headless; one compare round — second round is not applicable without code change).
