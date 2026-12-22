# Screen 8 — Catalog with category chips (ref `11.09.49 (1).jpeg`) — headless render
Rounds: 3 (before h1 → h2 → h3). Composition already matched (header, search, chips, category rows, nav). Fixed: chip text too small (15.5→18.5 u, w600, padding), title size 30.5→33 u.
Kept deviations (honest absence): category rows show a neutral icon tile, not stock photos (API has no category image); description/rating only when the server provides them (fixture shows «Пока нет отзывов» for no reviews); only categories returned by the server (fixture has 2).
Status: VISUAL_VERIFIED (headless). Navigation: Catalog is shell tab 2; Back returns to the originating tab (navigation_test); heart pushes Favorites route.
