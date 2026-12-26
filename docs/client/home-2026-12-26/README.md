# Client Home, design of 2026-12-26

Reference: `design/home-services/client/home-2026-12-26.png`.

`home-light.png` and `home-dark.png` are whole-scroll captures from `apps/zangar_client/test/home_design_shots_test.dart`
(opt-in, see `test/support/shot.dart`; `ZANGAR_PHOTOS` supplies stand-in pictures). They compare layout only: the data is
test data. They are not screenshots of the running app.

## Data rules

| Block | Source | Hidden when |
|---|---|---|
| Banners | Control banners (window, city) | none is live |
| Popular | services ranked by orders of the last 90 days | the city has no orders |
| Masters nearby | active masters of companies selling in the city; marked masters first | none |
| Seasonal, recommended | Control collections (recommended also takes featured services) | empty |
| Special offers | Control offers inside their window | no live offer |
| Recently viewed | server history; a guest's list stays on the phone | empty |
| Order again | the customer's completed orders | guest or none |
| New | services created in the last 90 days | none |

Control sets which blocks show, their order, card counts, publication window and per-city layout
(`docs/production/control/HOME_SCREEN_MANAGEMENT.md`). No demo content ships in migrations.
