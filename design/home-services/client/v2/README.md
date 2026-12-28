# Client Design V2 (owner reference, received 2026-12-28)

`ZANGAR_Client_Design_V2.html` is the owner's interactive prototype. Open it in a browser. For the Client app it
supersedes the earlier JPEG set where the two disagree (flows the HTML does not show keep the earlier references).

Rules that override the picture (AGENTS.md):

- The names, prices, ratings, review counts, distances, masters and reviews inside the prototype are demo data.
  The app shows backend data only, or nothing.
- The embedded photographs are illustrative mock-ups. They are not licensed production photography.
- OTP is 6 digits and comes from Keycloak. The prototype's demo code is never used.
- "Demo", "next stage" and "confirm as business" controls belong to the prototype, not to the app.
- Future verticals (taxi, delivery, food, market) are a scalability concept and are not built.
- "Online" presence, masked calls and a demo route on the map have no data source and are not shown.

## Follow-up references (received 2026-12-28)

- `zangar_checkout_and_tracking.html`: composition of order confirmation and of the order in progress.
- `zangar_orders_review_hub.html`: composition of the Services hub, the unified Orders tab and the review screen.

They take precedence over the V2 prototype for block order and composition on these five screens. Their colours are
the previous `ZHomeColors` set, so the palette stays the V2 one. The rules above apply to them too: the drawn map,
ETA and distance, "licensed master" tick, protected call, "from N ₸ · 40+ services" line and sample orders are
demo content and appear only when the backend provides the data.
