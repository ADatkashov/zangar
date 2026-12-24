> Superseded 2026-12-24: the owner replaced this reference. Current evidence: `../profile-settings-2026-12-24/`.

# Screen 28 — Profile (ref `11.09.49 (7).jpeg`) — headless render
Single round; composition matches (title + bell/settings, user card, quick tiles, menu card, destructive logout, bottom nav).
Honest absences (no backend/contract, no fake data or dead controls): wallet «Кошелёк ZANGAR / Пополнить» (no wallet service), «Промокоды» tile (no promo service), «Отзывы и оценки» row (no reviews-list API), «ZANGAR Plus» banner (out of scope), master-style photo (avatar placeholder, upload not in contract), «Арсылан Д. ✓» verified badge (no verification field — shows the name prompt when empty). Kept additions: «Выйти из аккаунта», «Обновить сессию» (real session controls). Fixture has no profile name.
Status: VISUAL_VERIFIED (headless).

## Second-round independent audit (2026-12-22) — README #8, ref `11.09.49 (7).jpeg`
Evidence: `round2-before-reference-vs-implementation.png` and `round2-after-reference-vs-implementation.png` are the same capture (no code change this round), harness `P1 home, catalog, orders, profile`.
Round 2a findings: header (title + bell + settings), user card, quick-tile row, menu card (Мои заказы / Поддержка / Безопасность / Язык / Тема with real values), destructive logout and bottom navigation match the reference composition. minor — quick tiles and the menu card use the shared `RefGroup`/`RefRow` and the 32 u tile radius (reference ~24 u) and rows are ~10 % taller (51 vs 45 px pitch); changing them would restyle the shared Profile/Settings group component, which also feeds screen 32 and the Home-side tabs owned by another audit, so it is recorded, not changed here. minor — the fixture has no profile name, so the header shows the honest «Укажите имя» prompt instead of «Арсылан Д. ✓».
Kept deviations (all honest absences, unchanged from round 1): wallet «Кошелёк ZANGAR / Пополнить», «Промокоды» tile, «Отзывы и оценки» row, ZANGAR Plus banner (no services/contracts), avatar photo and verified tick (no upload/verification field), phone under the name (client holds no phone value); real additions «Выйти из аккаунта» and «Обновить сессию».
No major or blocker discrepancy found. Status stays VISUAL_VERIFIED (2 rounds, the second without code change).
