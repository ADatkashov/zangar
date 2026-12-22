# Screen 7 — Home (ref `11.09.49.jpeg`) — headless render
Rounds: 2 (before h0 → h1). Composition (logo/bell, city, search, banner + dots, categories 4x2, popular cards, bottom nav) already matched; discrepancy fixed: category labels did not wrap to two lines («Сборка мебели», «Другие услуги») → tile horizontal padding 6→16 (shared `ZCategoryTile`, additive visual only).
Kept deviations (honest absence): banner artwork is a drawn illustration (no licensed banner image from API); popular cards show a neutral placeholder when the server sends no photo (ref shows stock photos); bottom nav label weight; status bar not part of app.
Status: VISUAL_VERIFIED (headless). Navigation: tab Home is the exit root; category/search open Catalog tab, Back returns (navigation_test).
