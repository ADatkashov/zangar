# ADR-012: One push notification contract for Home Services, Beauty and future services

Status: accepted 2026-12-19 · Scope: push delivery (FCM) for the ZANGAR Super App

## Context

Home Services (V39-V42) and Beauty (V7) each own a device table, a preference table, a transactional outbox, a worker and an FCM
provider. They are independent services with independent releases and databases (ADR-008); the Flutter side is the shared package
`zangar_push`. Before this ADR the wire shape was shared by convention only and the visible text lived in each provider.

## Decision

**What is shared (the contract, v1)**

1. *FCM data map*: `domain` (service key: `home`, `beauty`, ...), `app` (`client|business|pro|control`), `action` (domain event
   key), `eventId` (stable per business event, prefixed per domain where ids could collide, e.g. `beauty:`), `bookingId`/`targetId`
   (ids only). **No text, names, addresses, phones, amounts or tokens in data.** The apps route on `domain` + `action` + ids.
2. *Visible text*: rendered server-side from a per-domain catalogue keyed `domain:app:action` with RU/KK/EN, optional groups and
   a closed set of facts (order number, service title, visit time, coarse status). Home Services: `PushTemplates`.
3. *Categories → channels*: `orders` = `zangar_orders`, `reminders` = `zangar_reminders`, `support` = `zangar_support`
   (+ legacy `zangar_main` as the fallback). Created by `zangar_push`; every service targets only these ids.
4. *Preferences API* (per subject and app, stored by the owning service): `pushEnabled`, `hideDetails`, `ordersEnabled`,
   `remindersEnabled`, `supportEnabled`; partial PUT. `hideDetails` => title `ZANGAR` + neutral line, no order number, service or time.
5. *Device API*: `PUT/DELETE /api/v1/notifications/devices` on the owning service; one row per (app, installation); a token belongs
   to exactly one subject (a refresh or an account switch moves it atomically; sign-out revokes it and deletes the FCM token).
6. *Delivery semantics*: at-least-once with UNIQUE(device, event_key), claim with `FOR UPDATE SKIP LOCKED`, <= 7 attempts with backoff,
   24 h expiry, authorisation re-checked at send time, FCM `collapseKey`/`tag` = eventId.

**What is NOT shared**: business logic, event production (DB triggers / domain code), recipient rules, tables. Each service
produces its own events into its own outbox and renders its own catalogue. There is no cross-service join and no shared database.

**Token management**: the app registers with each backend whose events it must receive (the same FCM token may be registered in
Home Services and in Beauty; each service revokes only its own row). `zangar_push.PushApi` already takes the service `baseUrl`.

## Consequences

- A new service adds: its own outbox/worker/provider (copying the shape), a catalogue under its own `domain`, and event producers.
  The Flutter side adds one `PushApi(baseUrl)` and a route mapping for the new `domain`.
- Beauty keeps working unchanged: its data map already conforms (`domain=beauty`, `eventId=beauty:...`, `targetId`). Moving Beauty
  to the catalogue/categories/preferences of this ADR is a separate, tested change (no Flutter app calls Beauty yet).
- A shared Java library for the provider/worker was rejected for now: it would couple two independently released services for ~300
  lines; revisit when a third service needs it.
