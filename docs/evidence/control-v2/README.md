# ZANGAR Control, Home Services against Design V2

Each image: left the V2 prototype (`design/home-services/control/v2/`, Chromium, `domain('home'); go(<page>)`), right a
widget capture of the app (`apps/zangar_control/test/design_shots_test.dart`, fixture data, no live backend). Red bar
separates them. No authenticated DEV capture yet. Numbers and names on the left are prototype demo data.

Applied to every screen: V2 surface, text, border and accent colours in light and dark, pill filter chips, sidebar
gradient, wordmark and translucent active item. Dashboard: wordmark and date header, direction card with the real count
of open orders, quick actions, V2 metric cards. The direction switch appears when the operator also has a Beauty role
(these captures have no Beauty service; see `../beauty/control/`).

Screens keep their behaviour and the richer layouts of the earlier references. What is **not** aligned:

| V2 page | App screen | Not aligned |
|---|---|---|
| dashboard | Overview | label "Главная" (V2 "Обзор"); period chips and extra queues/insights kept; revenue/new/completed metric set differs (turnover comes from insights); no weekly bar chart card or "nearest time" agenda; attention list stays as queues |
| orders | Orders | monitor table with city/service filters instead of the five grouped chips; no "Create order" (operators cannot create orders); heading under a breadcrumb instead of V2 page title |
| detail | Order card | tabbed card instead of one scrolling page; no inline chat button |
| moderation | Reviews queue and service moderation | no single approve/reject queue of partners and services |
| branches | Business | companies, not branches (no branch model) |
| team | Specialists | table with verification instead of card list; no "Add specialist" (added by the company) |
| catalog | Catalog | table instead of card list |
| clients | Clients | table with KPI instead of card list |
| finance | Finance | payments table and tabs; no income hero or weekly bars |
| analytics | Analytics | tabbed reports and line/donut charts instead of four cards and weekly bars |
| reviews | Reviews | table; no average-score hero, no operator reply button there |
| support | Disputes and support | disputes table and questions segment instead of a ticket list |
| operators | Administrators | capture shows the no-permission state of the fixture operator |
| flags | Feature Flags | aligned: list and switches from the feature-flags service (`../beauty/control/final/flags-desktop-light.png`); section hidden without that service |
| audit, notifications | Administrators > audit, Events | no separate sidebar entries |
| settings, security, profile | Settings | one page with sessions and service health; prototype device/state switches are not product features |
| login, otp | Identity redirect | owned by Keycloak |
| phone bottom bar | unchanged | V2 shows Overview, Records, Moderation, Clients, More |
