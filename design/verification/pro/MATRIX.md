# Pro pixel-perfect matrix

Source of truth: the original JPEGs in `design/home-services/pro/` (95 WhatsApp JPEGs; 88 unique screens per `IMPLEMENTATION_STATUS.md`; 5 legacy `PRO-00x.png` superseded). Functional statuses do not imply design conformance.
Capture: `apps/zangar_pro/test/design_shots_test.dart` (+ `test/support/shot.dart`), compare with `scripts/design_compare.py`, evidence JPEG = `[reference | capture | 50% overlay]` at 512x768 per panel (ref canvas 1024x1536 = 512x768dp @2x).

| Ref | JPEG | Screen | Flutter | Visual | Functional | Found diffs | Fixes | Evidence | Accepted deviations | SHA |
|---|---|---|---|---|---|---|---|---|---|---|
| 27 | `...22.22.32 (3).jpeg` | Route to customer | `lib/ui/job_map_screen.dart` | DESIGN_LOCAL_VERIFIED | BACKEND_INTEGRATED | see PR #378 | rebuilt | `ref27-route.jpg` | no layers button (SDK), circle marker | PR #378 |
| 10 | `...22.22.29 (1).jpeg` | Home / dashboard | `lib/ui/dashboard_screen.dart`, `availability_card.dart`, `pro_chrome.dart`, `shell/pro_shell.dart` | DESIGN_LOCAL_VERIFIED | BACKEND_INTEGRATED | clover mark drawn as plus; fonts 10-15% too large; title/tile/card spacing; availability card text/switch/wave; tile labels; next-card status pill (yellow vs soft green); nav indicator/label sizes; background tint | `ProBrandMark`/`ProBrandRow` (four rounded squares), `ProBottomNav` (wide pastel pill, 4 tabs), switch scaled to 74x44dp, section/tile/card metrics to reference, cream ground `#FDF6F2`, assigned badge «Назначен» | `ref10-home.jpg` | initials avatar instead of a person photo (no photo API, no fake people); Material icon glyphs instead of the mock's custom icon set; sample data differs from mock | see PR |
