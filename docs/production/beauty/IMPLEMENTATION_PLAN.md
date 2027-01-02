# Implementation plan

Audit of `claude/sharp-clarke-k89wl2`, 2026-12-28 (code reading; nothing was run against DEV).

## What exists

- Beauty service: catalog, salons, specialists, appointments with history, capacity protection, reviews, direct payment, push
  outbox (off), Business/Pro/Control endpoints. Not deployed: no Render service or deploy workflow.
- Apps: only Client scaffolding (`lib/verticals/`, Home Services the only openable vertical). Business, Pro, Control: nothing.
- No app has a Beauty URL. Beauty OpenAPI has no response schemas.

## Blockers found by the audit

Resolved (not yet merged): specialist account linking, time-off conflicts, Control permissions and audit, response schemas.
Still open: Home Services client blocks and account deletion do not reach Beauty.

## Work order (each item is one mergeable stage; Beauty stays off)

| # | Stage | Apps |
|---|---|---|
| 0 | Merge batch 1; apply and verify the Beauty database; Render service and migrate/deploy/smoke workflows | |
| 1 | Specialist invite and linking, salon profile edit; time-off conflicts; client `expectedVersion` | |
| 2 | Control permissions, audit, partner and specialist moderation | |
| 3 | Response schemas in OpenAPI; `ZANGAR_BEAUTY_URL` in apps and workflows | all |
| 4 | Workspace registry package: membership probe, switcher, persisted choice | Business, Pro |
| 5 | Client: salons, booking, orders, payment, review | Client |
| 6 | Business: bookings, services, team, schedule, reviews | Business |
| 7 | Pro: day list, appointment lifecycle, reviews | Pro |
| 8 | Control: extract section routing, BFF second upstream, domain filter, registries | Control |
| 9 | Branches; specialist hours, breaks, blocks, individual prices; rooms and equipment | backend, Business |
| 10 | Slot hold with TTL, `EXPIRED`, `CHECKED_IN` | all |
| 11 | Events (outbox/inbox), realtime (ADR-021), chat (ADR-022), Beauty push registration | all |
| 12 | Client CRM, analytics and finance, metrics and alerts | Business, Control |

## Backend gaps the references require (`design/beauty/*/README.md`)

| # | Stage |
|---|---|
| 13 | Booking: date-range and specialist filters, admin and walk-in booking, history, available specialists, late mark, add-on approval, final price over "from" |
| 14 | Catalog: add-ons, specialist-service price and duration, categories management, guest slots, next free slot in lists |
| 15 | Salon: description, phone, payment requisites, booking and cancellation rules, special-date hours; specialist profile, portfolio, ratings |
| 16 | Client CRM (needs the privacy decision below), finance, analytics combined and per domain |
| 17 | Chat, visit reminders, support, complaints and disputes, restrictions, domain settings |

## Open owner decision

Beauty appointment views carry no client name or phone. Proposal: the salon sees the name and a masked phone for its own
bookings only; Pro keeps "salon client"; the client is told at booking. Not implemented until decided.

Cancellation windows, no-show limits, notification matrix and restriction measures on the references are placeholders.

## Decisions

- Domains plug in as feature modules behind a registry, not as `if beauty` checks.
- References for all four apps are in `design/beauty/`; they follow the existing design system.
- Draft PR #1011 (observability) changes the same app entry points and Beauty config; merge conflicts are resolved against
  whichever lands first.
- Over-limit files may not grow: extract from `control_shell.dart` before adding sections.
