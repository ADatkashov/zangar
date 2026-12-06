# ZANGAR Business

Flutter app for companies (partners) of Home Services: request queue, confirm/decline, assign or replace a specialist, cancel, the team list, and the services catalog editor.

- Sign-in: shared `packages/zangar_identity` (system browser, PKCE, client `zangar-business`, redirect `zangar-business://callback`). The account sees data only after Control links it to a partner (`POST /api/v1/control/partners`); otherwise the app shows "account not linked".
- Data: real partner API of `services/home-services` (`/api/v1/partner/booking-requests`, `/confirm`, `/decline`, `/assign`, `/cancel`, `/api/v1/partner/specialists`). The tenant is resolved by the server from the token; the app never sends or chooses a tenant and never sets a status locally.
- Services: list, create and edit offers, prices and hours through the partner API. The BIZ-R05 layout shows offer descriptions and catalog status, with a card action to remove or return an offer. Tap the card to edit it.
- Not built yet: reschedule screen (endpoint exists), analytics, calendar, employee management (Control creates and links specialists today).
- Design: `packages/zangar_design` (light and dark). Languages: RU, KK, EN.
- Tests: `flutter test` (API contract, UI scenarios with a server stand-in, 320dp at 200% text in all languages, dark). Not covered: device E2E, goldens against the Stitch PNGs.
