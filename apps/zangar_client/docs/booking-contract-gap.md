# Booking contract: what exists and what is missing

> **Update 2026-12-03:** the backend now exists as `services/home-services` (contract `services/home-services/api/openapi.yaml`, ADR-008 accepted). It is **not deployed** and the app does **not** call it yet: the app still wires `NotConnectedBackend`. The table below remains the list of calls the app needs; the service implements all of them (plus `cancel`, which the app does not use yet). Remaining client work: an HTTP `ServiceCatalog`/`BookingApi` (Bearer token from the SDK, `Idempotency-Key`, mapping `409 slot_taken` to `SlotTaken`), after a DEV deployment exists.

State of `main` at 015053b: there is **no** booking, catalog, slot or partner-confirmation API in this repository (`services/` holds only the CI fixtures `geography` and `feature-flags`; ADR-008 "Backend Platform Foundation" is *Proposed*, "no business MVP before owner agreement"). The consumer app therefore wires the screens to two interfaces (`lib/booking/repository.dart`) and the real build uses `NotConnectedBackend`, which fails every call with `ContractUnavailable`; the UI says "Каталог услуг пока не подключён". No sample data is shown in the real app.

## Needed from the backend (minimum for this scenario)
| Call | Used by | Notes |
|---|---|---|
| `GET /services?city=almaty` -> id, title, summary, priceFrom, master {name, photoUrl, rating, reviews}, included[], hours | Home, Service card | JWT audience `zangar-api`, role `consumer` |
| `GET /services/{id}/slots?date=YYYY-MM-DD` -> [{start, available}] | Schedule | unavailable slots are returned, not hidden |
| `POST /booking-requests` {serviceId, slot, street, apartment, comment} -> {id, status:"pending"} | Review | idempotency key header required (no duplicate bookings); `409 slot_taken` |
| `GET /booking-requests/{id}`, `GET /booking-requests` | Status, Requests tab | status in `pending, confirmed, declined, cancelled` set by the server only |
| partner side: `POST /partner/booking-requests/{id}/confirm|decline` | ZANGAR Business card | tenant-scoped; the client app never sets `confirmed` itself |
| `POST /booking-requests/{id}/cancel` (optional) | "Отменить заявку" in the mock-ups | not implemented in the app |
| master phone / contact policy (optional) | "Позвонить мастеру" | not implemented in the app |

Errors: problem+json with stable codes (ADR-008 item 5). No PII in error bodies or logs. Payment is out of scope.

## Not done in this pass
- ZANGAR Business incoming-request screen: only the Stitch mock-up exists (no Business app, no API).
- Any real network implementation of `ServiceCatalog` / `BookingApi`.
