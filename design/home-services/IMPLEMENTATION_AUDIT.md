# Home Services: implementation audit (Phase 0)
Date: 2026-12-05. Basis: main 1827c9b plus PR #86 (design only), NEXT_TASK.md handoffs, `services/home-services`, `apps/zangar_client`, `packages/zangar_identity`, `.github/workflows`. Nothing here was run against production.

## What exists (verified by reading the repository, not by running it)
| Area | State |
| --- | --- |
| Identity (Keycloak) | Live on DEV (Render Free). Four public clients `zangar-client/business/pro/control`, per-client roles and audiences, native phone sign-in for the client (flag on DEV). Do not rewrite. |
| Home Services backend | Spring service `services/home-services`, 14 OpenAPI operations: consumer catalog/slots/booking request create/list/get/cancel; partner list/confirm/decline and own offers (create, soft-deactivate); control `createPartner`. Tables: `partner`, `partner_member`, `service_offer`, `booking_request`. Status enum is only `pending, confirmed, declined, cancelled`. Double-booking guard (partial unique index), idempotency key, tenant resolved from `partner_member`. Deployed to DEV by digest, smoke and device scenario passed (per handoffs). |
| Client app | `apps/zangar_client`: sign-in, home, service, schedule, review, status, requests tab, profile; real `HttpBackend`; 37 tests; DEV APK from CI. Visuals come from an older Stitch project, not from the 2026-12-05 design. |
| CI/CD | Per-component workflows (`home-services*.yml`, `client-app.yml`, identity, terraform). Flutter 3.50.1 in CI. |
| Design (PR #86) | 51 PNG screens, tokens, components, flows, capability matrix, 38 review rounds. Not production code. |

## What does not exist
- ZANGAR Pro, Business and Control Flutter apps (no directories, no Android/web projects, no workflows).
- A shared Flutter design-system package (the client has its own `theme.dart`/`components.dart`).
- Backend: organizations/branches, employees, specializations, service areas, schedules, assignment/replacement, reschedule, `in_progress`/`completed` states, estimates and extra work, price approval, photos/object storage, reviews/ratings as verified data, disputes, notifications, audit log, feature-flag wiring for the product, geolocation/ETA, payments.
- Client-side: favorites, search/filters/sort beyond the catalog, saved addresses, map picker, tracking, reviews.
- Tests that span roles (multi-role E2E), golden/screenshot regression, Android native E2E.

## Constraints that decide the order of work
1. `AGENTS.md`/Constitution: independent service releases, Flyway expand-contract migrations, no cross-service coupling, Terraform for Render/Neon, no paid resources, no PROD changes, no new signing keys, no secrets in Git.
2. DEV runs on Render Free + Neon Free: new migrations and deployments go through the existing owner-gated workflows (`Home Services DB`, `Home Services Deploy`). I will prepare and test them in CI but a DEV deploy still needs the existing gates.
3. Payments, SMS, push, object storage and maps providers are not approved: only interfaces and feature flags may be built; no success may be faked.
4. Flutter is not preinstalled in the agent container; it is installed per session (3.50.1, same as CI). There is no Android emulator (`/dev/kvm` absent), so device E2E and signed APKs rely on CI and the owner's device. Widget screenshots (golden) can be produced locally.
5. Backend status machine must come first: every client/pro/business screen depends on it.

## Plan (vertical slices, small PRs)
- P1 Foundation: `packages/zangar_design` (tokens from design-system/TOKENS.md, light/dark ThemeData, status badges, cards, states) + RU/KK/EN string scaffolding; client migrates to it.
- P2 Backend lifecycle v1 (Flyway V3, OpenAPI 0.2 expand-only): add `partner` organization fields needed for assignment, `assigned_master`, states `assigned/en_route/in_progress/completed`, transitions guarded by a state machine with optimistic locking (`version`), reschedule, assignment, audit table.
- P3 Client MVP on the real API (home, catalog, service, slots, order, status timeline) using the design package; goldens vs Stitch PNGs.
- P4 Business app (new): queue, assign, team; P5 Pro app (new): accept, arrive, start, complete.
- P6 estimates/extra work/price approval; P7 reviews/disputes; P8 Control; P9 maps/notifications interfaces + flags; P10 hardening; P11 DEV release.
Each slice: tests, CI green, CodeRabbit, merge per rules, NEXT_TASK update. A slice that needs an owner gate (DEV migration/deploy, registry credential, paid resource) is prepared and reported as blocked, and independent slices continue.

## Honest scale note
The brief covers four apps plus a large backend. It cannot be finished in one session; progress is reported per slice with what was actually built, tested and merged.
