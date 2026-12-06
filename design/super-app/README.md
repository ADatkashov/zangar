# ZANGAR Super App — design concept (Stitch)

Status: IN PROGRESS (2026-12-06). Design-only: no Flutter, backend, Identity or Terraform changes.
Principle: Design for the Super App. Build for the MVP. Scale without redesign. ZANGAR is the platform; Home Services is the first service; MVP is the first release.

## Audit (Phase 1)
- Reuse as-is: tokens and components in `packages/zangar_design` (indigo `#3730A3`, background `#FAF7F2`, graphite `#2B2D33`, Manrope/Inter, radius 12, `ZangarColors`, `ZCard`, `ZStatusBadge`, state views). The new Stitch design system `assets/4374796440215869209` was created from the same seed values: no parallel palette.
- Reuse: Home Services screens HS-001…HS-028, PRO-001…005, BIZ-001, CTRL-001/002 in Stitch project `1020489410004847614` (kept intact; they become the content of the Home Services module).
- Change: Home Services Concept A home becomes the *module* home (with «Выйти в ZANGAR»); the Super App home is a new platform screen. KUNDE projects are not touched.

## Two levels
- Level 1, Shell (service-agnostic): onboarding, phone auth, Главная, Сервисы, Заказы, Профиль, search, notifications, addresses, support, language/theme.
- Level 2, Service modules: own screens, categories, orders, inner navigation. Home Services is the first. A module is registered by a backend feature flag; the shell renders tiles from that list, so a new service adds a tile and a module, not a redesign.

## Navigation decision
Global bottom bar: Главная · Сервисы · Заказы · Профиль. Alternatives considered: (a) 3 tabs without Сервисы — rejected, the catalog must scale beyond the home grid; (b) 5 tabs with a centre action — rejected, no single primary action exists across services; (c) drawer — rejected, low discoverability. Inside a module the global bar is replaced by the module's own navigation plus a persistent «Выйти в ZANGAR» exit. The Заказы tab aggregates orders of all modules (service chip + status pill) and deep-links into the module's order screen.

## Editions
- Launch Edition: full shell, Home Services the only active service, no fake services; the single non-tappable «Скоро» block is a labelled roadmap with one real action («Уведомить меня» — needs a backend capability before implementation).
- Future Vision (concept only, badge «Future Vision · концепция», NOT roadmap): multi-service grid, cross-service active orders, ZANGAR Maps preview. Used to test scalability; nothing here may be implemented before Home Services MVP is complete.

## Apps
Client = shell + modules. Business and Pro show a service-independent frame («Сервисы организации», «Сервисы, где вы работаете», «+ Подключить сервис»). Control shows ecosystem sections; non-MVP sections muted with «Скоро».

## Artifacts
See SCREEN_REGISTRY.md (Stitch ids) and FLUTTER_PLAN.md.
