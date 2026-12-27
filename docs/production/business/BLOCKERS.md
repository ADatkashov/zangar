# Blockers (external or owner-gated)

## Owner actions (from NEXT_TASK.md, 2026-12-20)
1. Import `.github/rulesets/main.json` — `main` not truly protected, `ci-gate` not enforced (sandbox gets 403).
2. Maven dependency mirror decision — Maven Central 429s GitHub runners; backend/APK CI on main was red on 2026-12-20. Blocks any backend-changing PR and APK-based DEV capture.
3. Java 25 vs toolchain 21 (#605/#608).
4. Bucket lifecycle rule; `ZANGAR_ENV=dev` on DEV Render.
5. DEV verification owed: real FCM push, photo upload per app, Identity per-IP rate limit.
6. Gradle dependency verification metadata.

## Product/owner decisions (functional matrix)
- D6 / ref 28 «Complete order»: decided by the owner and built (company owner/manager completes with a reason, audited). No longer a blocker.
- D7: consumer catalog refs 57-62 are context only (not built in Business).
- B8: service views/conversion/revenue are not tracked server-side (honest absence).
- B11: no server definition of on-time %. B12: revenue KPI needs a product definition of the number.
- B2: customer call-through is a DEV mock provider; production telephony provider missing. B13: invite delivery is a DEV mock notifier.

## DEV verification (open)
- Sign-in and the orders list are verified on DEV (`dev-app-login-capture.yml`). The emulator dies before the other screens; more RAM and no Vulkan did not help (see NEXT_TASK.md). No physical device in this environment.

## Scope
- Brief directions with no owner reference (analytics, support, security, settings, Beauty management, finance beyond the partner report): not designed or built here; needs owner references or an explicit scope decision.

## Backlog needing backend
- Executor photo upload from Business and executor chat (no contract). Pro app UI for stages/comment (Pro owner).
- Done since this list was written: reschedule reason, service analytics, service archive, service type/visit fee/add-ons, moderation state.
