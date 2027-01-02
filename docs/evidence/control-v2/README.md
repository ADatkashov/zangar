# ZANGAR Control, Home Services against Design V2

Each image: left the V2 prototype (`design/home-services/control/v2/`, Chromium, `domain('home'); go(<page>)`), right a
widget capture of the app (`apps/zangar_control/test/design_shots_test.dart`, fixture data, no live backend). Red bar
separates them. No authenticated DEV capture yet. Numbers and names on the left are prototype demo data.

Applied to every screen: V2 surface, text, border and accent colours in light and dark, pill filter chips, sidebar
gradient, wordmark and translucent active item. Dashboard: wordmark and date header, direction card with the real count
of open orders, quick actions, V2 metric cards. The direction switch appears when the operator also has a Beauty role
(these captures have no Beauty service; see `../beauty/control/`).

## Second wave: V2 layout of the sections

`w2/round1/` and `w2/final/`: left the prototype, right the app (`apps/zangar_control/test/v2_shots_test.dart`, fixture
data). Round one is the state before the layout work, `final` the state after the fixes. `final/phones.png` shows the app
at 390x844; the prototype has phone frames only for the dashboard and orders (`phone-dashboard.png`, `phone-orders.png`).
The finance capture inside the shell shows the fallback list without a finance server; the server-backed payments list is
the `finance-server` capture of the same test.

What still differs, and why:

| V2 page | App | Kept difference |
|---|---|---|
| all | all | no direction switch when the operator has no Beauty role; section subtitle and refresh stay; label "Главная" (V2 "Обзор") and some sidebar names differ |
| dashboard | Overview | (minor) period chips and extra queues kept; phone counters one per row (V2 two by two); no weekly bars or agenda card |
| orders | Orders | no "Create order" (operators cannot create orders); counters and city/service filters behind a filter button; own segment set; time column kept (overdue hint); map view toggle |
| detail | Order card | further tabs (estimate, specialist, photos, messages, statuses, payment) under the summary; app bar says "Заказ"; extra facts and specialist cards |
| moderation | Moderation | partner card has one "Проверить" (approval needs the authority confirmation on the details screen); no service moderation API; review queue only publishes |
| branches | Business | companies, not branches (no branch model) |
| team | Specialists | no "Add specialist" (companies add them); tabs for requests and services |
| catalog | Catalog | no "Add service" unless the server offers the editor; publish switch and featured star on the card; category and city tabs; no duration (not in the list contract) |
| clients | Clients | status pill beside the chevron |
| finance | Finance | no weekly bars (no daily series in the payments summary); no commission card in direct mode (awaiting and returned instead); search and filters kept |
| analytics | Analytics | average payment instead of average check, cancelled share instead of rating (no platform rating in the data); popular services without an amount; further tabs and breakdowns below |
| reviews | Reviews | publish/unpublish instead of "Answer" (no client identity; replies live on the review detail) |
| support | Disputes and support | no "New ticket" (operators do not open tickets); category, priority and SLA counters behind a filter button |
| operators | Administrators | capture shows the no-permission state of the fixture operator |
| flags | Feature Flags | aligned: list and switches from the feature-flags service (`../beauty/control/final/flags-desktop-light.png`) |
| audit | Audit log | real filtered table; the prototype shows only its empty state |
| notifications | Notifications | real feed has disputes and reported problems only |
| security | Security | passkey and security policy are stated as unsupported |
| settings, profile | Settings | one page with sessions and service health |
| login, otp | Identity redirect | owned by Keycloak |
