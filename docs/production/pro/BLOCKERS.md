# Blockers (real, external)

| Screen(s) | Blocker | Needed from the owner | Source |
|---|---|---|---|
| Auth (2-3), all signed-in screens on PROD | Real SMS provider and legal approvals; DEV uses the fake provider | Provider contract, approvals | `design/home-services/pro/IMPLEMENTATION_STATUS.md` |
| 26-27 Maps | Production hosting for tiles / routing | Hosting decision | same |
| 34 Call customer | Real telephony provider for masked calls (DEV mock) | Provider | same |
| 47-52 Photos | Bucket lifecycle rule for unconfirmed/oversize uploads (Terraform); real-device camera/gallery check | Owner action 4/5 in `NEXT_TASK.md` | `NEXT_TASK.md` |
| 14, 15 Push | One real FCM push on DEV not yet verified | Owner action 5 | `NEXT_TASK.md` |
| Release | `main` ruleset not imported; Maven Central 429 for GitHub runners; DEV capture needs a green APK run on main | Owner actions 1, 2 | `NEXT_TASK.md` |
| 37 Reschedule result | Reschedule decision is only a free-text support reply: no approved/rejected state and no approved new slot in the API | Backend contract change (additive DTO fields + OpenAPI), separate small PR. Analysis 2026-12-22: the request is a support ticket handled in Control (`/control/support-requests/{id}/reply`); a structured decision needs a Control-side approve/reject action that also moves the job slot (booking reschedule), i.e. Control + Business/booking areas owned by other agents and a product decision on who approves (company vs platform support). Not started to avoid touching those areas; needs owner/agent coordination | `design/verification/pro/screen-37-reschedule-result/COMPARISON.md` |
| 38 | Pro photo delete badge (refs 49/52) | Needs owner decision: backend delete endpoint exists on branch `claude/pro-photo-delete` (PR #849 closed) but `ops/check-runtime-grants.sql` forbids DELETE on `booking_photo` (evidence table). Options: (a) approve `GRANT DELETE` + update the grant check, (b) soft delete (`deleted_at`, migration, all readers filter). Until decided the Pro grid shows no delete badge (honest absence). | owner |
| 4, 5 Linking | Specialist is linked by Control/company (no self-connect) - product rule, not a defect | - | IMPLEMENTATION_STATUS rules |

Environment note: Flutter was not installed in the sandbox; it was installed from the official repository at tag 3.50.1 (CI `FLUTTER_VERSION`). Local Gradle/JVM checks depend on the Maven mirror problem above.
