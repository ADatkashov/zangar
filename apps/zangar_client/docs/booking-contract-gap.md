# Booking contract: what exists and what is missing

> **Update 2026-12-04:** the app now has a real HTTP implementation, `lib/booking/http_backend.dart` (`HttpBackend`), wired in `main.dart` through `IdentitySession.send` (Bearer token from the shared Identity SDK, one refresh+retry on 401). `NotConnectedBackend` remains the default of `ZangarApp` and is used by tests that check the honest "not connected" state. Contract: `services/home-services/api/openapi.yaml`. The DEV origin is `AppConfig.homeServicesUrl` (override: `--dart-define=ZANGAR_HOME_SERVICES_URL=...`).
>
> Client rules: the status is only what the server returns; every submit carries an `Idempotency-Key` that is stable for the same draft (a retry after a timeout cannot create a second request); `409 slot_taken` becomes `SlotTaken`; slots keep the Almaty wall clock and the wire offset is learned from the slots answer; an empty apartment is sent as `"-"` (the server requires a value, the screen treats it as optional); requests time out after 100 s (Render Free wake-up).
>
> What is verified: `test/http_backend_test.dart` (contract-level, against a fake server shaped by the OpenAPI file, through the real SDK session) and the DEV smoke `services/home-services/ops/dev_smoke.py` (live API, no Flutter). What is NOT verified: the app against the live API on a device (see NEXT_TASK.md).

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
