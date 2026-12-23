# Blockers (external or owner-gated)

## Owner actions (from NEXT_TASK.md, 2026-12-20)
1. Import `.github/rulesets/main.json` — `main` not truly protected, `ci-gate` not enforced (sandbox gets 403).
2. Maven dependency mirror decision — Maven Central 429s GitHub runners; backend/APK CI on main was red on 2026-12-20. Blocks any backend-changing PR and APK-based DEV capture.
3. Java 25 vs toolchain 21 (#605/#608).
4. Bucket lifecycle rule; `ZANGAR_ENV=dev` on DEV Render.
5. DEV verification owed: real FCM push, photo upload per app, Identity per-IP rate limit.
6. Gradle dependency verification metadata.

## Product/owner decisions (functional matrix)
- D6 / ref 28 «Complete order»: only Pro completes, the consumer confirms. Business completion authority changes the order state machine. Screen stays BLOCKED; the Business UI must not show a «Завершить заказ» button until decided.
- D7: consumer catalog refs 57-62 are context only (not built in Business).
- B8: service views/conversion/revenue are not tracked server-side (honest absence).
- B11: no server definition of on-time %. B12: revenue KPI needs a product definition of the number.
- B2: customer call-through is a DEV mock provider; production telephony provider missing. B13: invite delivery is a DEV mock notifier.

## Sandbox limits (this session)
- No emulator/device: all visual checks are the headless harness (`test/support/shot.dart`), not DEV device captures.
- `dev-app-login-capture.yml` needs a successful APK run on main and the protected `dev` environment; not dispatchable from here.

## Scope
- Brief directions with no owner reference (analytics, support, security, settings, Beauty management, finance beyond the partner report): not designed or built here; needs owner references or an explicit scope decision.

## Backlog needing backend (separate small PRs, per the section process)
- **Reschedule reason (ref 26 «Причина переноса»)**: `reschedule` accepts only the new slot; the reference has four reasons (client request / specialist busy / extra materials / other). Needs a Home Services API change (`reason` enum on the partner reschedule + event detail + OpenAPI + Flyway only if stored outside `booking_event` detail), consumer/Pro visibility decision, backend tests. Until then the screen shows no reason picker and keeps the honest info text. Not built here: backend Gradle builds are unreliable in this sandbox (Maven 429) and shared-API changes go in their own PR.
- ~~Executor work-stages/master comment (ref 24) and estimate editing (ref 25)~~ — backend `V65__order_stages` + Business UI delivered on branch `agent/refs2425` (2026-12-22). Still open: executor photo upload from Business and executor chat (no contract; photos are produced by the Pro app); Pro app UI for stages/comment/revise (follow-up for the Pro owner).

## Section C backend backlog (2026-12-22)
- B-C1 Service analytics endpoint (views, order-transitions, revenue, daily series, period filter) — needed by ref 41/43; currently honest «—».
- B-C2 Delete/archive service (`DELETE /partner/services/{id}` or archive state) — ref 43 «Удалить услугу».
- B-C3 Service type (home/office), visit fee and add-on options on `Service` — refs 35/36/38/40/42.
- B-C4 Moderation state for services + counts in list — ref 33 «На модерации».
Each is a separate small backend PR (shared API change); UI stays honest until they land.
