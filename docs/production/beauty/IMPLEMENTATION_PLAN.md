# Implementation plan

Audit of `claude/sharp-clarke-k89wl2`, 2026-12-28 (code reading; nothing was run against DEV).

## What exists

- Beauty service: catalog, salons, specialists, appointments with history, capacity protection, reviews, direct payment, push
  outbox (off), Business/Pro/Control endpoints. Not deployed: no Render service or deploy workflow.
- Apps: only Client scaffolding (`lib/verticals/`, Home Services the only openable vertical). Business, Pro, Control: nothing.
- No app has a Beauty URL. Beauty OpenAPI has no response schemas.

## Blockers found

- Nothing writes `specialist.subject`: a Pro account cannot be linked to a Beauty specialist without SQL.
- Beauty Control endpoints check only the `control` role: no operator permissions (ADR-016) and no audit of writes.
- Home Services client blocks and account deletion do not reach Beauty.
- Time off does not check existing bookings.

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

## Decisions

- Domains plug in as feature modules behind a registry, not as `if beauty` checks.
- There are no Beauty references for Business, Pro or Control. As the owner's specification allows, concepts follow the
  existing design system and are documented here when built.
- Draft PR #1011 (observability) changes the same app entry points and Beauty config; merge conflicts are resolved against
  whichever lands first.
- Over-limit files may not grow: extract from `control_shell.dart` before adding sections.
