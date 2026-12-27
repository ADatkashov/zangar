# ADR-010: Maps and geography providers behind replaceable interfaces

Status: Proposed (agent-authored 2026-12-13 after the maps/geolocation research; needs owner acceptance for the production-provider choice — the DEV choice is already implemented as the provider default and needs no key, card or payment).
Date: 2026-12-13

## Context

Verified current state of the four apps (main `10d9435`, 2026-12-13):

- **Client** has the only real map: `flutter_map` + OpenStreetMap raster tiles
  (`apps/zangar_client/lib/checkout/address_map.dart`, public tile server, © OSM
  attribution, dark mode by palette inversion), built behind an injectable
  `AddressMapBuilder` typedef, so tests use a fake. Geolocation is
  `geolocator` on demand only ("my location" tap; permission states are mapped,
  never prompted at start). Address search and reverse geocoding go through the
  home-services backend (`GET /api/v1/me/geo/search|reverse`), never directly
  from the phone, and the server limits every point to the order city's box
  (V18/V20 city table). The backend implementation is
  `NominatimGeoProvider` behind the `GeoProvider` interface — one request per
  second to the public Nominatim instance, with a bounded queue and a cache;
  failures are honest 502/503, never empty results.
- **Pro** has no in-app map. The job screen opens Android directions through a
  `MethodChannel` intent built from the street **text** only
  (`"$street, Almaty, Kazakhstan"` hardcoded in Kotlin). Backend PR #246 added
  nullable `latitude`/`longitude` to `ProJobView`; this PR consumes them.
- **Business** and **Control** have no maps or coordinates at all (partner
  address is free text; onboarding address is text).
- Orders already persist the customer point (`booking.latitude/longitude`,
  V18, pair-checked, city-box-checked server-side) and saved addresses keep it
  (`user_address`). No specialist position is stored anywhere: live tracking
  does not exist in any app or endpoint.
- **ZANGAR Maps** in this repository is only a name in the strategy
  (`MASTER_STRATEGY.md`: "separate project, initially pragmatic open data /
  provider abstraction, not a full commercial map competitor") plus the
  `services/geography` CI fixture (a `/healthz` stub, not a maps service) and
  the `geography` registry entry (`implementation: pilot`, fixture scope).
- The owner's separate **kunde-maps** platform (`ADatkashov/kunde-maps`,
  Apache-2.0 code, ODbL data) is a real, already-built OSM-based maps stack:
  self-hosted PMTiles (Kazakhstan) on R2, a custom FTS5 Search/Places API
  (1.45M-row index, live on Render Free DEV), a Valhalla Routing API (live on
  DEV, verified 2026-12-13: Almaty centre → Сатпаева 24 = 3664 m / 328 s), web
  and Flutter clients, and a Flutter SDK (`kunde_maps_sdk` 0.2.1,
  `publish_to: none`, pinned by git commit) with `KundeMapView` (MapLibre),
  `PlaceSearch`, `LocationPicker`, `Geolocation`, `Routing`/`RoutePreview`,
  `NavigationView`, `Eta` and feature flags, configured by `--dart-define`
  URLs with **no API key in the mobile build** (public quotas; per-key quotas
  are server-to-server only). Its known gaps, verified live 2026-12-13:
  house-number search ranking (the Almaty "Сатпаева 24" row exists in the index
  — the kk query finds it — but the ru query loses it in a geo-blind,
  importance-ordered retrieval pool), any query containing the city name
  returns zero address results (city tokens are not indexed on address rows),
  and there is no reverse-geocoding endpoint or SDK call. No live traffic.

Provider research (official pricing/docs fetched 2026-12-13; details in the
session report): 2GIS demo key is free for 1 month / non-commercial with small
search/routing quotas (1000 units), production is paid in RUB packages and KZ
payment acceptance is unconfirmed. Yandex Maps free use requires open access,
no data storage and no monitoring use cases; KZ production geocoding starts at
about 1,064,000 ₸/year per 1000 requests/day tier. Google mobile Maps SDK loads
are unlimited-free but a billing account (card) is mandatory even inside free
caps; geocoding/routing caps are 10k/month then ~$5/1000. Mapbox mobile is
metered by MAU (25k free), temporary geocoding/directions have 100k/month free,
permanent geocoding has no free tier. HERE Base Plan gives 30k free
transactions/month per API and confirms full premium house-number geocoding
and turn-by-turn routing coverage for Kazakhstan, but excludes asset-tracking
/ optimisation use cases (Enterprise needed) and does not declare KZ traffic.
Public OSM infrastructure (Nominatim ≤1 req/s total, tile.openstreetmap.org,
OSRM demo server) is development/light-use only by policy: no SLA, commercial
production use can be cut off without notice, and attribution/ODbL applies.

## Decision

1. **Apps consume maps only through replaceable seams that already exist or
   land with this PR:**
   - Server: `GeoProvider` (search/reverse) and the new `RouteProvider`
     (distance + duration, profiles driving/walking/cycling) in
     `services/home-services/.../geo`, exposed as
     `GET /api/v1/me/geo/search|reverse|route` (roles consumer+pro for route;
     both points inside the city box; failures are 502 `*_unavailable`, never
     invented data). The provider is chosen by configuration
     (`zangar.geo.base-url`, `zangar.geo.router-url`), so swapping the
     implementation — self-hosted Nominatim/OSRM, or an adapter over the
     kunde-maps APIs — needs no app or contract change.
   - Client map widget: the injectable `AddressMapBuilder` / `LocationSource`
     pattern. The same pattern is the agreed shape for Business/Pro/Control
     map screens; the shared `packages/zangar_maps` extraction (named in
     MASTER_STRATEGY as the shared maps SDK) is a follow-up slice, not done
     here, to avoid colliding with the active Client/Pro lanes.
2. **DEV default (this PR, no keys/cards/payment):** public Nominatim and the
   public OSRM demo behind the interfaces above, raster tiles from the public
   OSM tile server in the Client only. These are explicitly **not**
   production-grade (OSMF/OSRM demo policies). The OSRM provider parses a real
   `routes[0]` answer and maps any failure to 502; it was verified live
   (Almaty centre → Сатпаева 24: 3662 m / 318 s on the public demo).
3. **Production target is the owner's own stack**, in this order:
   self-hosted tiles + geocoding + routing on the Kazakhstan OSM extract
   (Geofabrik daily PBF ≈219 MB; Shortbread/OpenMapTiles PMTiles ≈1.5 GB
   prebuilt exist), i.e. the kunde-maps platform, after its three verified
   search gaps are fixed (geo-aware retrieval before the pool limit, city
   tokens indexed or stripped query-side, a reverse-geocoding endpoint) and
   re-benchmarked on house-number addresses in Almaty and the other launch
   cities. Until then, no public OSM endpoint serves production traffic.
4. **Pro routes to the exact stored point.** `Job` carries
   `latitude`/`longitude` from `ProJobView` (API 1.32.0, #246); the Android
   directions intent receives coordinates when present
   (`destination=lat,lon`) and falls back to the previous street-text behaviour
   for orders without a point. In-app map screens for Pro/Business/Control
   remain a later slice on the same seam.
5. **Live specialist tracking is not built in this slice.** It needs a product
   decision (consent scope, retention, who sees the position) plus a backend
   contract: foreground-only share during `enRoute` via the existing job state
   machine is the proposed MVP shape, stored server-side with the specialist's
   token, read by the customer of that order and by Control. Battery-aware
   throttling and a visible "sharing on" state in Pro are part of that slice.
   The `livePositions` feature flag already exists in the kunde-maps SDK
   config model, which aligns with this shape.

## Alternatives considered

- **Google Maps Platform** — best-known SDKs and unlimited-free mobile map
  loads, but a billing account/card is required before any use, KZ coverage
  for geocoding/routing/buildings is not officially tabled (Address Validation
  does not list Kazakhstan), and per-request pricing applies after small caps.
  Rejected as the default; remains a fallback if the owner accepts billing.
- **Yandex Maps** — strongest declared KZ address base (>3M addresses, entrance
  precision) and an official Flutter MapKit, but free terms exclude
  monitoring/commercial storage cases and KZ production pricing starts at
  ~1.06M ₸/year per service tier. Owner decision needed; not blocked on.
- **2GIS** — CIS coverage and an official Flutter SDK, but the demo key is
  1-month/non-commercial with 1000-unit search/routing quotas and production
  payment from Kazakhstan (non-RF cards) is unconfirmed. Not a no-owner-action
  path.
- **Mapbox** — generous temporary-geocoding/directions free tiers (100k/mo)
  but mobile is MAU-metered, permanent geocoding is paid from the first
  request, kk coverage is "limited", and data is largely OSM-derived anyway —
  strictly worse than self-hosting the same data for this project.
- **HERE** — KZ coverage is the best officially confirmed (premium house
  numbers, navigable routing) and 30k transactions/month are free, but the
  Base Plan excludes asset tracking/optimisation, KZ live traffic is not
  declared, and an Enterprise contract is a paid owner decision.
- **Stay on public OSM endpoints for production** — rejected: OSMF and OSRM
  demo policies forbid production/commercial load and may cut access without
  notice; tile policy likewise. Acceptable for DEV only, which is how the
  current code already treats them (see the comments in
  `NominatimGeoProvider` / `address_map.dart`).

## Consequences and risks

- The contract surface grows by one additive operation (201 total):
  `GET /api/v1/me/geo/route`. Apps that do not call it are unaffected.
- DEV behaviour is unchanged for search/reverse; routing is new capability
  with no consumer UI yet (ETA display in Client/Pro is a follow-up slice
  once live tracking or a stored favourite origin exists to route from).
- Production still needs an owner-approved step before launch: either deploy
  the self-hosted kunde-maps stack (fixing the three search gaps first) or
  buy a provider licence. No paid commitment is made by this ADR.
- ODbL: OSM-derived data and any derived database carry attribution
  (`© OpenStreetMap contributors` is already rendered) and share-alike duties
  for derived databases; the kunde-maps repo keeps code (Apache-2.0) and data
  (ODbL) licensing separate, and ZANGAR must do the same. Legal review is
  required before a commercial derived database is published.
- Address quality in OSM is uneven outside Almaty; the city-box server check
  plus manual pin entry (already shipped in Client checkout) remains the
  safety net, and any production search launch needs a house-number audit per
  city against ground truth.
- Implementation update (2026-12-13): Business order detail consumes the Flutter
  SDK seam from decision 1 — `kunde_maps_sdk` 0.3.0 (pinned by git commit
  `74afd2f`) renders the stored customer point via `KundeMapView` behind an
  injectable builder, fed by additive `latitude`/`longitude` on the partner
  booking view (combined API 1.40.0). The backend DEV geo/routing provider
  switch to kunde-maps remains config-gated and blocked on the three search
  gaps above; tiles render from the DEV PMTiles defaults until dart-defines
  say otherwise.

## Verification

- Backend: `OsrmRouteProviderTest` (stub-server parse, 503→502, NoRoute→502),
  `ContractDriftTest` (201 operations), `CheckoutApiTest` routing cases
  (consumer+pro OK, business 403, bad profile 400, outside-city 422) — all run
  locally 2026-12-13 (see NEXT_TASK.md maps entry for exact commands/results).
- Pro app: `flutter analyze` clean; full `flutter test` green including the
  new coordinates mapping test and the updated directions-channel argument
  test.
- Live probes 2026-12-13 (no keys): public Nominatim search/reverse for
  Сатпаева 24, Алматы (43.2366, 76.9251); public OSRM route 3662 m/318 s;
  kunde-maps DEV routing 3664 m/328 s; kunde-maps DEV search defects
  reproduced and root-caused in its `services/search/server.py`.

## Update 2026-12-24: external navigation

The owner asked for a hybrid: ZANGAR Maps stays for in-app maps and coordinate picking; navigation to a point is handed to the
user's own navigator by deep link (`packages/zangar_maps_launcher`, all four apps). No provider SDK, API or payment. Only the
backend's coordinates leave the app. Provider conditions and open items (Yandex unsigned-launch limit) are in the package
README.
