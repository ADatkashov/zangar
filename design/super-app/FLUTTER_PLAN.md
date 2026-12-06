# Flutter implementation plan (Phase 9) — PROPOSAL, not implemented

Constraints: keep working backend, API, Identity/Keycloak and security unchanged; extend `packages/zangar_design`, do not fork it; selective CI per app.

1. `zangar_design`: add `ZServiceTile` (active / coming-soon non-interactive), `ZOrderCard` (service chip + `ZStatusBadge` + date + price), `ZBottomSheet`, `ZDialog`, `ZSearchField`, `ZOfflineBanner`, `ZModuleHeader` (back to ZANGAR); golden tests light/dark; contrast tests for new pairs. No new colours without the owner.
2. Shell in `apps/zangar_client`: `ServiceModule` interface (id, title, icon, route, entry widget, enabled flag); `ServiceRegistry` filled from a feature-flag source (initially a local list with only `home-services`; backend flag endpoint is a prerequisite, check what exists first). Router: shell tabs (Главная, Сервисы, Заказы, Профиль) + module sub-navigators; module exit returns to the shell.
3. Move existing Home Services screens into `lib/modules/home_services/` without changing logic or API clients; keep existing tests green at each step.
4. Unified Orders tab: reads Home Services orders only (no universal order service exists; constitution forbids a cross-business order store). Aggregation is client-side per module interface `OrderSummarySource`.
5. Localisation kk/ru/en for shell strings; theme switch light/dark/system; language sheet.
6. Business/Pro: replace Home Services-specific headings with service-agnostic frames; Control: sidebar sections with disabled «Скоро» entries (UI only).
7. Gaps needing backend/owner decision before UI: «Уведомить меня» subscription, notifications, saved addresses, maps (HS-011), photo storage. Show as disabled/absent, never fake.
Acceptance per step: `flutter analyze --fatal-infos`, widget tests, goldens, 320 dp and 200 % text checks, device run — report only what actually ran.
