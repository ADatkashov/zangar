# Client V2: implementation plan

Reference: `design/home-services/client/v2/`. Gaps: `BACKEND_GAP_ANALYSIS.md`. Status: `CURRENT_PROGRESS.md`.

## Ownership (one writer per area)

| Stream | Owns | Depends on |
|---|---|---|
| Design system and shell | `packages/zangar_design` tokens, `apps/zangar_client/lib/shell`, strings | - |
| Home Services backend | `services/home-services` (next migration V85) | - |
| Beauty backend | `services/beauty` (next migration V8), its OpenAPI is the Flutter contract | - |
| Beauty Flutter | `apps/zangar_client/lib/beauty` | Beauty OpenAPI |
| Unified orders, payments, chat | `apps/zangar_client/lib/orders`, `packages/zangar_chat` | Beauty backend |
| Profile and native | `apps/zangar_client/lib/account`, `security` | - |

Business, Pro and Control are not changed by these streams.

## Order of work

1. Backend: Beauty booking fixes and consumer contract; Home Services verticals configuration.
2. Client: V2 palette, navigation (Home, Services, Orders, Profile), Services hub, Home.
3. Client: Beauty catalog, salon, booking; unified orders.
4. Beauty payments, chat, realtime, push.
5. DEV: Beauty deployment (owner approval for Terraform apply), APKs, DEV captures, iOS build.

## Rules

- Ratings, prices, availability and distances come from the backend or are not shown.
- Beauty is visible only when the server enables the vertical and the build has a Beauty URL.
- A screen status is raised only with a capture compared to the reference.
