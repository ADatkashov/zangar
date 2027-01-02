# Client V2: backend gap analysis

Audit of `main` at `dfa537b` (2026-12-28), by reading code. "Suspected" means not yet reproduced by a test.

## Home Services (`services/home-services`, Flyway V84)

Already there: server-ordered Home sections, catalog search/filter/sort, service details with gallery and master,
favorites of services, booking with saved addresses and photos, full order lifecycle, estimates, direct payment
(client claim, partner confirm), disputes, reviews (rating, comment, 5 photos, 3 tags), order chat with receipts,
realtime, notifications, profile, account deletion, security.

| Gap | Plan |
|---|---|
| No server-driven list of verticals (per city, order, names, icon, on/off) | New endpoint and table, managed by configuration/Control |
| `FavoriteController` `lang` parameter is bound as `langParam` (suspected) | Reproduce with a test, fix |
| No public review texts for a service or master | Public, anonymised review list |
| `OrderCard` has no payment state or unread chat count | Add optional fields (backward compatible) |
| Favorite masters have no list endpoint | Add list |
| Review tags are three fixed columns (V2 shows four other tags) | Keep the three server tags; recorded deviation |
| No urgent/ASAP dispatch, only an `urgent` flag | "Нужно сегодня?" is not shown until availability for today exists |

## Beauty (`services/beauty`, Flyway V7, not deployed)

Already there: category and service catalog, slots, idempotent booking with exclusion constraints, cancel,
reschedule, completion confirmation, one review per visit with Control moderation, partner/pro/control APIs,
notification devices (Android only).

| Gap | Plan |
|---|---|
| A booking of another master can block a chosen master's slot (suspected, `SlotsService.isAvailable`) | Reproduce, fix |
| "Any master" bookings can overbook under concurrency (suspected, no lock) | Reproduce, fix |
| No public salon list/detail (hours, gallery, rating) | Add |
| No public master list; client cannot choose a master | Add |
| One service per appointment | Multi-service booking with summed price and duration |
| No public reviews or rating aggregates | Add |
| No favorites | Add (salons) |
| No direct payment claim/confirm | Add, following ADR-019 (claim never equals paid) |
| No chat, no realtime | Second step, after booking works end to end |
| Push is Android only | Second step |

## Cross-cutting

- Unified orders: each vertical keeps its own lifecycle. The Client merges two paged lists into one display model;
  no cross-service database access (Constitution 2, 3).
- Universal search: the Client queries both services. No shared search index yet.
- `services/feature-flags` and `services/geography` are CI fixtures and are not used.

## External dependencies (owner)

- Beauty on DEV needs Terraform changes and an approved apply (`dev` environment), a new image and deploy workflow.
- Photo storage for Beauty (bucket) and push for iOS need owner decisions.
- Licensed photography, real SMS provider and PSP: unchanged, see `../BLOCKERS.md`.
