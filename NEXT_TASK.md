# Next task

## ZANGAR-BUSINESS: company logo row on «Редактировать» (BZ-V3-131, 2027-01-02, local commit, not yet in a PR)
Node `127:143312`: «Логотип · Заменить/Добавить» after the address. New OWNER-only
`POST /api/v1/partner/profile/logo` and `/confirm`, `PartnerProfile.hasLogo`, migration `V137__partner_logo.sql`.
The logo is saved as soon as it is picked. Host captures `design/verification/business/bz_v31_131_{before,after}.png`.
Not checked on DEV (server deploy and photo storage there unverified); no screen status raised.

## ZANGAR-BUSINESS: team screens follow their V3.1 frames (2027-01-02, local commit, not yet in a PR)
Add employee (127:142468), employee orders (127:142645) and reviews (127:142631), Pro connection (127:142563),
company members (9645:156143). Kept although not drawn: the Pro invitation switch on the add form (the only way to send
an invitation). Compared on host captures only; no DEV capture yet and no screen status raised.

## ZANGAR-PRO: V3.1 screens against DEV captures (2027-01-02)
Merged: #1512, #1533, #1545 (sign-in, estimate editor, photos, waiting for company, headers) and the Pro capture steps
(#1516, #1530, #1540, #1548, #1553). Latest runs: 53262175935, 53266738555. Next: ZANGAR-FIGMA's verdicts, Today with an
accepted order (010/029/031, needs DEV order states), splash (001). Details: `docs/production/pro/AGENT_STATE.md`.

## ZANGAR-BUSINESS: busy calendar follows BZ-V3-081 (2027-01-01, local commit, not yet in a PR)
Specialist busy calendar (`employee_activity_screen.dart`, node `127:142668`): the week view is the switch, a
scrolling day strip and the day's bookings. Removed: «⋯» menu and week grid, week navigator, day heading, free-gap
rows, three stat cards, schedule footer, muted non-working days. Cancelled and declined requests are not shown.
Host captures `design/verification/business/bz_v31_081_{before,after}.png`; no DEV capture yet. Month mode has no
V3.1 frame and is unchanged.

## ZANGAR-CLOUD: global data channel is ON on DEV (2027-01-01)
Owner-approved in the ZANGAR-CLOUD chat. #1391 merged (de077235); Identity Realm Apply 53177646939 (clients
`zangar-svc-home`, `zangar-svc-beauty`); Global Channel DEV `on` 53177781996 (trust and identity). All three services
ready at 18:12 UTC. Home backfilled existing records by itself: at 18:12 `core.identity_record` held 49 profiles (names,
city), 2 addresses and 1 operator record from `home`. The owner had been told only new records would be copied.
ZANGAR-DB reports 8 accounts in `zangar-dev` with numbers outside the test patterns (not checked by ZANGAR-CLOUD);
the owner kept the channel on (said in the ZANGAR-CLOUD chat). ZANGAR-DB checked: none of those 8 had a record in
`platform_db` after the backfill; their new activity is copied from now on.
Account deletion end to end passed on DEV (ZANGAR-BEAUTY, run 53196557202, checked by ZANGAR-DB): blocked while a
Beauty visit was active, then carried out in Home and Beauty, both domains acknowledged, tombstones on both streams.
Home's deletion execution was switched on for that test only and restored. Off: Global Channel DEV `off` (owner).

## ZANGAR-CLOUD: platform-core is on DEV (2027-01-01)
Owner-approved in the ZANGAR-CLOUD chat. Render free service `zangar-dev-platform-core` (`srv-dcru09942hec73bomua0`):
plan 53172008686 (1 add, 0 change, 0 destroy), apply 53172147776, Platform Core DB `rotate` 53172313706 (schema `core`
of `platform_db`, grants checked), deploy 53172605687 of `sha256:8bd258990ea2fbadcc7fe09777d366e16666e1a825eb8faa73601abb5a3d9209`
(health UP, anonymous channel read 401). A plain `dev` plan afterwards: No changes (53172918206). Not done: no service
sends to it, the channel is not switched on. It shares the workspace's free Render instance hours.

## ZANGAR-QA: DEV regression of the day's flows (2027-01-01)
PASS in the apps on DEV: price proposal chain on Z-100207 (53169185201 completes it), Pro day off add/remove
(53161037584); Control dispute decisions by ZANGAR-CONTROL (53168456176, 53168951366). Walker fixes up to #1377,
evidence in `docs/quality/DEV_ACCEPTANCE.md` (#1378, #1380). Open: client and company screens after a dispute
decision; review in the Client app (H06); demo services without a category are hidden from Client catalog
categories; the estimate screen shows no «approved» mark after Client approval. DEV is not yet complete.

## ZANGAR-PRO: job in work, stages and profile leftovers (2027-01-01, merged in #1359)

Job in work (Figma `9625:87162`, not yet owner-accepted), «Этапы и комментарий» (`127:203280`), profile and schedule
leftovers are on `main`; DEV capture run 53166436097. The opt-in capture tests are fixed (#1370). #1385 moves the job
screen to the V3.1 back app bar. Not seen on DEV: the schedule working-time line. Details:
`docs/production/pro/AGENT_STATE.md`.

## ZANGAR-BUSINESS: V3.1 (2027-01-01, branch `claude/kind-mayer-uor83j`)

#1234 (bd273797) ported the Business app to V3.1; #1346 (611b509e) added the in-progress dispute, price proposal,
specialist days off and states 180-191. DEV capture 53155298491 covers #1234 only (15 screens, passed). Next: DEV
capture of #1346, BZ-HS-029 visual re-check, push settings (134), shared `zangar_design` V3.1 widgets; the DEV company
has empty profile fields.

## ZANGAR-FIGMA: Design V3.1 QA and acceptance (2026-12-30, branch `claude/sharp-galileo-snb2u9`; PR #1101 merged as 1e7e64be)
- 2027-01-01: added the Beauty completion rule and the Home Services A1 dispute (unfinished order) to V3.1; RU Light re-clicked (`qa-report.md`), other variants script-checked. Next: compare new DEV captures of Client/Business/Pro/Control with V3.1 and send differences to the app agents; owner acceptance of V3.1.

Agent `ZANGAR-FIGMA` owns ZANGAR Figma Design System & Acceptance. V3.1 is **not accepted**. Owner decision 2026-12-31: click only RU Light; other variants are script-checked and labelled as not clicked. RU Light click run finished 2026-12-31: 16253 PASS of 18287, 14 FAIL (explained), 1288 not tested. P1 found against the owner final-amount decisions (completion without approved amount) fixed in Figma Pro/Business/Client. DEV capture comparison: docs/design-system/v3.1/app-conformance.md. Next: compare each app with V3.1 from real DEV captures and give app owners the differences. State, open tasks and how to resume: `docs/design-system/v3.1/qa-state/AGENT_STATE.md`. No Flutter or backend changes until the owner accepts V3.1.

## Beauty stream (ZANGAR-BEAUTY): DEV checks with sign-in (2027-01-01)

Merged: #1223 (7eebad8c, salon owner role; Beauty DEV deploy 53069013231, smoke 53069443663), #1245 and #1258 (Client
Beauty tour). DEV: B11 passed (run 53081612991); B03 passed (ZANGAR-QA). B04 passed (ZANGAR-CLIENT). Open: B10 has no check; account
deletion through the global channel passed end to end on DEV (#1427, run 53196557202, one synthetic client): held while
the visit was live, erased and sign-in disabled after the cancel. Home Services DEV was switched to carry out deletions
for that run with the owner's permission and switched back (deploy dep-dcs10eom7kps73as123g).

API walk of the visit lifecycle on DEV (`beauty-dev-demo.yml`, input `scenarios`; #1355, #1360, #1410): run 53187465569
passed, DEV_ACCEPTANCE B05-B08 and B12-B14; app screens were not checked. Open: B09 notifications and live updates.

## ZANGAR-HOME-SERVICES: DEV gaps (2027-01-01, branch `claude/vigilant-cannon-3b760s`)

Merged: #1205 (8a158ec0; on DEV per ZANGAR-DB: migrate 53041329384, deploy 53042708647, DEV Smoke 53043341879),
#1219, #1225 (bdf40d0d, owner decision A1, V132; migrate 53069942329) and #1235 (2878c71f, company estimate), all on
DEV per ZANGAR-DB (deploy 53073254285, DEV Smoke 53074050697), and #1242 (033243ae, specialist time off, V133; migrate
53075407115, deploy 53075721514, DEV Smoke 53076046024, per ZANGAR-DB). #1249 estimate history (dbefcfc9, V134; migrate 53085209777, deploy
53085342409, DEV Smoke 53085645195, per ZANGAR-DB) and #1266 (0c445944, refund audit QA-0012, DEV order fixtures)
are merged. #1272 (9bc5428d, Home block order of Figma V3.1, V135) is merged, DEV rollout asked of ZANGAR-DB.
DEV order fixtures passed (run 53087753759). #1280 (9d153528, QA-0021) is merged. V135 DB, Deploy and Smoke runs on DEV passed (53091117682,
53091302280, 53091671683). #1289 (435bb1e7, QA-0022 Pro part) and #1310 (864e8a29, direction names, V136) are merged and on DEV (ZANGAR-DB: rehearsal 53112440280, migrate 53112758301, deploy 53112959928; DEV Smoke 53116899879 passed, with time off and the operator decision on a started order).
Next free Home migration: V137. The same smoke covers dispute,
company price and time off; DEV Smoke 53125364883 covers estimate history and the repeated Pro report; 53162106124 (#1352) the company-opened dispute, company estimate approval and the direct payment record. #1358 is on DEV (deploy 53165747532, Smoke 53166544366); #1362 followed (deploy 53167488642, Smoke 53168081513). The mandatory service category is on DEV (deploy 53172500426, Smoke 53173337576). Next: Device Fixtures run categorises its three services; ZANGAR-BUSINESS removes «no category» from the edit form. Control `scheduled` group (#1475) and #1433 are on DEV (deploy 53225865506, Smoke 53226192187). Control can add a city, and city/banner writes work under the runtime role (#1492, DB run 53238759424, deploy 53238916205, Smoke 53240386236); standing priority is the V3.1 screen port: backend fields and DEV states on the app agents' request. State and open items: `docs/home-services/AGENT_STATE.md`.

**ZANGAR-DB** (database architecture) identity and state: `docs/database/AGENT_STATE_ZANGAR-DB.md`.

## Database platform: Home DEV at V131, platform-core pipelines (2026-12-31, ZANGAR-DB)

Home DEV: V121-V124, V130, V131 applied (migrate 53022019296 after rehearsal 53021621879 and Neon snapshot
`snap-cool-salad-bgrtd243`), deploy 53022546185, DEV smoke 53023600524; redeploy of #1188 53030906073. platform-core has
image, DB and deploy workflows and a Terraform plan input, all manual; nothing of it ran on DEV then.
Live on DEV since 2027-01-01 (ZANGAR-CLOUD: Terraform Apply 53172147776, DB 53172313706, deploy 53172605687); no channel
is switched on and no service reads `platform_db`.
Since then: Platform Core DB rehearsed on a Neon branch (53046670155); Beauty DEV at V41 (migrate 53044265954, deploy
53045043213); Home redeployed with #1219 (53065274688, smoke 53066636369).
Home DEV at V136 (migrate 53112758301, deploy 53112959928, smoke 53117094825, 2027-01-01); Beauty DEV at V42. Longer restore points need
the owner to remove old Neon branches. Next free Home migration number: V137.
Owner: switching the channel on, retention periods, readers of the central audit. Home migrations V132/V133 are ZANGAR-HOME-SERVICES'; the next free number is V134.
The section below is the earlier state of the same day.

## Database platform: stage 5 merged, Home rehearsed (2026-12-31, ZANGAR-DB)

All stage 5 code is in `main` (#1148, `0a0b2f32`), off by default; the entries below that say "not pushed" are history. Home
V121-V124 and V130 passed a rehearsal on a Neon copy of DEV (run 53007761754); DEV stays on V120.
Next: ZANGAR-BEAUTY rehearses Beauty V40/V41 after #1183; the DEV apply needs a free Neon branch (owner decision).
The channel end-to-end script now waits until both domains have applied their identity stream before it drops
restrictions (race seen on #1182).

## Database platform: stage 5, global channel per marketing audience (2026-12-31, branch `s5-audience`, local, not pushed, ZANGAR-DB-AUDIENCE)

#1094 (with main up to `c029bb05`) is merged into the stage 5 work. Home sends consents and delivery preferences of
CLIENT, PRO and BUSINESS with their audience, applies platform withdrawals, limits, quiet hours, app push opt-outs and
deletion holds to each audience on its own, backfills and reconciles all three, and purges the new tables on erasure.
Beauty erasure also deletes refused promo code attempts. Off by default; no DEV/PROD, no paid resources, synthetic data.

Checked locally: Java suites home-services 806 (1 skipped), beauty 239, platform-core 64, global-data 27, db-routing 58,
0 failures; `unittest discover -s tests` 508 (6 skipped); registry, hardcode, architecture, layering, complexity and API
contract checks; `migrations.py check` and `validate` (home-services, beauty, platform-core: clean, upgrade from main,
shards); `global-channel-e2e.py`; Home `ci-db-privileges.sh` (image built from the local jar, not the CI Dockerfile).
Not run: CI, the Dockerfile builds, Flutter suites (no Flutter change of this work).

Open:
- Merge order: V120 (#1102, open) must reach main and DEV before Home V121-V124 (#1103, open), or one is renumbered.
- `mkt_audience_member` is not sent and nothing feeds it: separate decision.
- Retention of `beauty_promo_redemption` of erased accounts is undecided (kept under the pseudonymous id).

Next: after #1102 merges, push `s5-audience` as the stage 5 wiring pull request (after #1103 if it is ready first).

## Cloud platform for Kazakhstan and self-managed GitLab (2026-12-30, ZANGAR-CLOUD)

Added and locally verified, nothing provisioned: Yandex Cloud KZ Terraform (`infrastructure/terraform/cloud`, roots
`kz-dev|stage|prod|platform`), release/rollback scripts (`infrastructure/deploy`), GitLab CE server, runner, backup and
restore (`infrastructure/gitlab`), cost model and docs (`docs/infrastructure`), ADR-026 (proposed). Finding: personal
data of Kazakhstan users must be stored in Kazakhstan, so Render/Neon (Frankfurt) cannot hold PROD data. Owner
decisions and next steps: `docs/infrastructure/AGENT_STATE.md`.
An independent review of PR #1111 found first-deployment defects (database role names, lost hosts, registry access,
Keycloak clustering, backups); they are fixed and checked locally, not on a cloud.
2026-12-31: release scripts, a monitoring host, TLS from the load balancer to the hosts (#1122, #1141, #1149) and
Telegram secret delivery; still nothing provisioned. Before PROD the owner decides on the unverified backend
certificates (`docs/security/PRODUCTION_READINESS.md`); monitoring hosting options: `docs/infrastructure/COST_MODEL.md`.

## ZANGAR-CONTROL: first audit batch (2026-12-30, branch `claude/beautiful-bell-vb9imu`)

Control pushes now go only to active operators with `ORDERS_READ`; access grants and catalog changes are recorded in
`control_configuration_event`; the app no longer offers actions the role lacks, confirms session revocation and shows a
failed permission load. Local: Control 551 Flutter tests, Home Services suite, green. Not verified on DEV. State, open
defects and owner decisions: `docs/production/control/AGENT_STATE.md`. Menu sections follow the read permissions.
Merged as #1109 (`151c8c2`). Analytics now says when data is partial. Next action: the open defects listed in the agent
state file.

## Beauty stream (ZANGAR-BEAUTY): DEV on Beauty V26, demo and QA fixtures (2026-12-31)

Merged #1142 (specialist-service link), #1163, #1165. DEV Beauty migrated and deployed (V25, V26; runs 52974784177,
52975182634, smoke 52975915795); demo 52976042238 passed with a masked phone and created the QA fixtures. Not done:
Beauty screens signed in on the four apps; vertical `beauty` enabled on DEV 2026-12-31 (owner; direct SQL, no Control audit entry). B15 deployed. B3 server side done (V41, not on DEV; app screens pending). Next: B5, B6 — details in
`docs/beauty/AGENT_STATE_ZANGAR-BEAUTY.md`.

## Beauty stream (ZANGAR-BEAUTY): DEV migrations up to Home V105 / registry V6 (2026-12-30)

Agent state: `docs/beauty/AGENT_STATE_ZANGAR-BEAUTY.md`.

DEV is migrated (Home V105, Beauty V24, platform_db 0,1,3,4,6) and runs the services of `ddee2df2`; all four apps signed
in and showed DEV data. Record, restore points and run ids: `docs/database/DEV_ROLLOUT_2026-12-30.md`. Open: check the
distributed Control APK on a real phone (it kills the CI emulator); Neon rehearsal and restore-point branches stay until
the owner agrees to delete them; QA-0001 is VERIFIED on DEV (2026-12-30 19:13 UTC: with the flag
service asleep Beauty answered `503 direction_unavailable`, the flag service took 100 s to wake, then Beauty answered
200); a future move of Almaty is blocked by 40 companies with another profile city.

Audit 2026-12-30 (`docs/beauty/CAPABILITY_MATRIX.md`, no P0 found by code reading): fixed the specialist decline that
always answered 404, and uploaded Beauty photos are now recorded as a copy without location and device metadata (not on
DEV yet). Next: specialist-to-service link (migration after #1094), final amount for "from" prices.

## Quality: Business and Pro screen walkers repaired (2026-12-31, PRs #1088, #1091, #1093)

DEV on main with `169f703`: `--verify-pro` (run 52905920856) passes and captured Pro reviews; `--verify-business`
(run 52905918418) passes and captured the Business call-through (test-mode dialog). Two Business best-effort steps were
still skipped, both walker faults: Today summary never passed because the home link reads `Details ›` while the walker
waited for `Details`; the company edit menu tap is sometimes lost and the walker then tapped the header again. Both are
fixed in the walker with unit tests, not yet verified on DEV (the workflow runs from main).
Run 52917135935 after the merge of #1118 (two attempts): the walker now reaches Today summary and the CI emulator dies
opening it (QA-0026), losing every later screen. The step now runs last (#1125).
Run 52924864452 on Business APK 52914866107 (`ca23b94`): attempt 1 did not get the phone number into the sign-in field;
attempt 2 signed in and captured 16 screens including `company-edit`, then the emulator died at Today summary again
(QA-0026), so the run is red. `company-edit` shows empty name and phone: `GET /partner/profile` returns the stored
partner columns, so the DEV fixture company most likely has no profile (not checked in the database). The call dialog
shows the raw provider mode (QA-0027, Business). Next action: check Today summary on a real Android phone.

## Database platform: stage 5, split switches, erasure replay, channel e2e in CI (2026-12-30, branch `s5-final`, local, not pushed, ZANGAR-DB-FINAL)

`s5-domains` + `claude/zealous-davinci-dkx1ic` (the merge changed no file), plus: Beauty has separate identity, companies
and cities switches on top of `ZANGAR_GLOBAL_ENABLED` (all off; the channel alone sends only audit events); Home and
Beauty keep pseudonymous ids of erasures (`global_erasure_log`, in the unreleased `V130`/`V40`) and replay them on
request after a platform restore (platform-core README, "Restore"); `platform-core.yml` builds Home and Beauty and runs
`scripts/global-channel-e2e.py`. Main up to #1110 and #1112 is merged in (Home keeps main's pooled
`taskScheduler`; `SchedulingConfig` stays the only scheduling switch). Local runs on the merged tree, synthetic data, no failures:
Beauty 227, Home 756 (1 skipped), platform-core 64, global-data 26, db-routing 58, python 469 (6 skipped), scripts 58
(control and dev tests), e2e 13 steps including `pg_restore` with the replay (3 min
16 s without builds); gitleaks and the quality, migration and API contract checks passed. Nothing on DEV or PROD; the
workflow change has not run on GitHub. Merge after #1094 (unchanged). `docs/ci-cd/DEPENDENCY_GRAPH.md` was not
regenerated (shared CI owner).

## Database platform: stage 5, both domains integrated and checked locally (2026-12-30, branch `s5-domains`, not pushed, ZANGAR-DB-MERGE)

#1102 head + `s5-home` + `s5-beauty` + main (#1093, #1095, #1098). Fixed: the migration job of platform-core (identity
or trust on) and of Home (account deletion execution on) did not exit. Local runs, synthetic data: Java 1150 tests (1
skipped), python 467 (6 skipped), scripts 90, no failures; `scripts/global-channel-e2e.py` (Home, Beauty,
platform-core, includes a `pg_restore` of platform_db) passed; migrations validate, three images and both privilege
scripts passed. Nothing on DEV or PROD, no CI run. Both gaps noted then (one Beauty switch, no replay of deletions after a
platform restore) are closed on `s5-final` above. Merge after #1094 (#1094 must renumber Home V106-V119 if #1102 goes first).

## Database platform: stage 5, Home wired to identity, companies and cities (2026-12-30, branch `s5-home`, local, not pushed, ZANGAR-DB-HOME)

Home sends identity records, consents, settings, account deletion and company profiles, applies withdrawals and
erasures, backfills and reconciles; `V130`; every part off by default (`services/home-services/README.md`, "Global data
channel"). Local evidence only: Home tests and `scripts/global-channel-e2e.py` against a real platform-core, synthetic
data; nothing on DEV or PROD. Before it can be used: realm client, platform and Home switches, the erasure domain list
(`home,beauty`), retention decision. Remaining: #1094 is open, so its Pro and Business audience consents
are not sent or restricted; when it merges, renumbering is not needed (V130 is above V120) but its consent tables need
the same capture, restriction and hold, and `city_move_catalog()` must be checked. Not done: consuming identity
profiles, addresses and devices; reporting deletions completed before the switch; several-shard end-to-end run with a
real platform-core.

## Database platform: stage 5, Beauty wired to platform-core (2026-12-30, branch `s5-beauty`, local, not pushed)

ZANGAR-DB-BEAUTY. Beauty `V40`, off by default (`ZANGAR_GLOBAL_ENABLED`): outbox, relay, city and identity projections, deletion answers
and purge, backfill and reconciliation (`services/beauty/README.md`, "Global data channel"). Nothing on DEV or PROD, no
realm client. Merge order: `V40` after #1094 (Beauty `V25`), or #1094 renumbers above it. Before switching on: realm
client, platform-core modules, retention approval.

## Database platform: stage 5 modules integrated (2026-12-30, #1102, ZANGAR-DB)

Cities, companies, identity and trust are merged on the stage 5 foundation (#1097). Added: a deletion asked by one
domain stays pending until every required domain agrees; one minimised identity stream per domain; company profiles
forget an erased account; `scripts/global-channel-e2e.py` (local, disposable: Home to platform-core, outage, module off,
Home switch off; passed once). Off by default, nothing deployed. Merge after #1094: its Home V106-V119 are below this
branch's V120 (CityMoveTest and the channel tests passed with those files added). Not done: wiring Beauty or Home to
identity, cities or companies; Home's account deletion still disables the shared sign-in without asking the platform.

## Database platform: stage 5, central Security & Trust (2026-12-30, #1102, ZANGAR-DB)

platform-core module `trust` (`core` V40): append-only central audit, pseudonymisation on erasure, optional retention,
Control read API. Home queues security events and account erasures for it (`V120`, `ZANGAR_GLOBAL_ENABLED`, off by
default). Nothing deployed; no realm client, no reader list, no retention period. Before merge: #1094 uses Home
V106-V119 and #1095 edits `AccountDeletionService`; merge `V120` after #1094, or one of the two is renumbered. Not done:
Beauty wiring, incidents and fraud in platform-core, removal from the domain journals on erasure.

## Database platform: stage 5 foundation, ADR-025 (2026-12-30, merged #1097, ZANGAR-DB)

Independent retest of fixed defects (ZANGAR-QA): 14 moved to VERIFIED. New guards for QA-0018, QA-0019 and QA-0020
(Java, Pro and Control tests), each shown to fail with its fix reverted. Open: QA-0004..0006, 0012, 0015 (NEW),
QA-0021..0027 (TRIAGED, owning streams). Merged as `c930f582` (#1144). Final report: `docs/quality/FINAL_REPORT.md`; the task is not fully
done, its last section lists the rest (Beauty UI E2E first). `main` is not protected on GitHub (owner action).

## Database platform: stage 5 foundation, ADR-025 (2026-12-30, branch `s5-foundation`, local, not pushed)

Owner accepted the six global database decisions. Added `platform/global-data` (outbox, inbox, state streams,
projections, snapshot recovery) and `services/platform-core` (schema `core` of platform_db) with a reference aggregate.
Off by default; nothing deployed, no domain service wired, no realm client created. Local runs: global-data 23,
platform-core 12, db-routing 58, python 456 (6 skipped) and scripts 90, no failures. Next: cities, companies, identity
and consents, central audit, domain integration, migration rehearsal (module boundaries and migration versions in
ADR-025). Retention and erasure must be verified before personal data is copied.

## Database platform: stage 5, first increment, verified copy of global tables (2026-12-30, merged #1092, ZANGAR-DB)

Operator command `globalCopy` (platform/db-routing) copies the platform-bound tables of Home and Beauty into the new
`global_entity_copy` table of platform_db (registry migration `V6`) and reconciles counts and checksums; personal data
only with `--include-personal`. Nothing runs it, no service reads or writes the copy, no cutover, nothing on DEV or
PROD. Stage 5 is not finished: decisions needed before a cutover are listed in `docs/database/GLOBAL_COPY.md`.
Local runs, no failures: db-routing 58, Home 718 (1 skipped), Beauty 203, feature-flags 36, python 456 (6 skipped),
migrations check and architecture, layering, hardcode and complexity scripts. Next action: push, CI, review.

## CI/CD platform (2026-12-31, ZANGAR-CICD)

Agent state and open items: `docs/ci-cd/AGENT_STATE.md`. Dependabot now watches every Java service and library under
`services/` and `platform/`. #1048 waits for the owner's `@dependabot rebase`. `main` is not protected until the owner
imports `.github/rulesets/main.json`.

## Database platform: stage 8 metrics and alerts (2026-12-30, branch `db-metrics`, local, not pushed)

Routing, shard, pool, registry, schema-version and replica-queue meters in db-routing and both services; city-move
meters in feature-flags; 14 alert rules in `infrastructure/observability` and a feature-flags scrape job. New shared shard
migration `V5` (`zr_schema_state()`). Nothing is scraped or deployed anywhere; what stays unmeasured:
`docs/database/MONITORING.md`. Local runs, no failures: db-routing 51, Home 717 (1 skipped), Beauty 202, feature-flags 35, python 455
(6 skipped), promtool rule tests, migrations validate for Home and Beauty, quality scripts. Next action: push, CI, merge.

## Database platform: moved-shard read cost and security events across shards (2026-12-30)

- V105: `city_id` in the demand-count index. Popular catalogue with policies on, 1 client p50 117 -> 15 ms (routing off 12 ms); numbers in `docs/database/LOAD_TESTING.md`. Text search stays 15-45% slower after a move (JIT). The load harness now builds the Java-migration indexes (V88), which it had skipped.
- Control security summary and event list query every shard and add up, instead of the `union` report, so the 200000-row cap no longer applies; with several shards the list pages the first 10000 events.
- The index build in V105 blocks writes to `booking_request` while it runs. Not deployed to DEV.

## Marketing wave 4: content library, agent draft review, metrics, Business screens (2026-12-30, branch `claude/adoring-bohr-5ow8dy`)

Waves 2a and 3 are merged (PR #1054, PR #1064). This part adds migration V104, a content library with review and
scheduling (a calendar date only, nothing is published), stored AI agent tasks with human review, marketing counters
and read-only company promo codes and figures in Business (no creation form: a code has no customer effect yet).
Counters are not scraped and alerts are only suggested. Nothing deployed or DEV verified. Open owner decision: who
funds a promo discount. Next action: Control content and review screens, CI, merge.

## Design V3 stream (2026-12-30)

Figma V3 is finished for owner review: per-app UX audit (`docs/design-system/v3/ux-*.md`) and a cross-app pass
(`consistency.md`); the presentation PDF and prototype links were sent to the owner (PDF not stored in Git). Checked by
Figma scripts and screenshot samples only: no presentation-mode click-through, device, user test or native KK review.
`screens-*.md` frame lists are partly stale. Owner to decide: V3 itself, the logo, Pro tab names (mock-ups keep
"Сегодня"/"Расписание", app says "Главная"/"Календарь"), "bps" versus percent in Control, double Control wordmark. Already
decided: Control keeps commissions and payouts (0%, Direct Payment Mode), Client keeps the "Сервисы" tab. Product gaps:
no write-to-support for connected companies in Business; a new support request without photos pushes no operator
notification. No Flutter rollout before the owner approves.

## Database platform: stages 6-7 merged by #1061 (2026-12-30)

The owner allowed merging after #1050. Routing stays off; nothing was applied on DEV or PROD (Home V90, V91,
V100-V103 and Beauty V23, V24 run on the next DB migrate, with restore branches). Next: fix the catalog slowdown that a
city move causes, and the security report row cap, before any real move; then stage 8 metrics and stage 9 load tests.

## Database platform: `stage7` merged with Security & Trust #1050 (2026-12-30)

- V96 (`security_trust`) runs before V100-V103. Its seven tables are `global` in `city_move_catalog()` (V100, V101); `security_event` is gathered by Control reports (V103). New endpoints have shard rules; fraud rules add counts over all shards.
- With several shards: security events stay on the shard that served the action; the `union` report has a 200000-row cap that the append-only `security_event` will reach.
- Verification numbers and the gitleaks result are in the #1061 report; re-run CI on the pushed head.

## Database platform: `stage7` on current `origin/main` (2026-12-30)

`origin/main` `02d12e0c` (with #1035, #1034, #1039, #1033, #1037, #1036, #1055-#1058) is merged into `stage7`. Home migrations are now
`V100`-`V103`, Beauty `V24`; marketing tables and endpoints are classified for city move and routing. Fixed on the way:
a cross-shard booking self-deadlock, a Beauty migration job that never exited, row-level security that made popular
search about twelve times slower (now switched on only by a city move), and needless trigger work. Routing-off
overhead against main: `docs/database/LOAD_TESTING.md`. Open before any real city move: after a move the policies are
on and the catalog is much slower (not solved), plus the limits in `docs/database/SHARD_ROUTING.md`.

## Database platform: `stage7` on the Beauty #1032 base (2026-12-29, local, not pushed)

`claude/zealous-davinci-dkx1ic` (with main and #1032) is merged into `stage7`. The Beauty city move migration is now
`V24` and covers `specialist_schedule` and `specialist_break`; contact columns and walk-in `source` move with the visit.
New endpoints are routed; client list paging, realtime, Control analytics, the booking limit, contact erasure and the
expiry job work across shards. No new Home endpoints came with the direction switch. Local runs: Beauty 182, Home 595
(1 skipped), db-routing 49, python 211, quality scripts — no failures.

## Database platform: Home Services request routing across shards (2026-12-29, branch `stage7`, local, not pushed)

One Home instance serves all shards with `ZANGAR_ROUTING_PRIMARY_SHARD` (off by default): a rule per endpoint
(`routing/endpoints.txt`, unclassified fails closed), merged lists, Control reports over the gathered rows of all
shards (V103), payment callbacks routed by provider reference, stale moved rows hidden by RLS (V102), jobs and realtime
per shard, account deletion across shards. `ShardedApiTest` and `ShardedJobsTest` pass on two PostgreSQL 17;
home-services 563 tests, 0 failed, 1 skipped. Open: retained source copies keep a deleted user's city rows; reports
copy whole tables per request (row limit, not load tested); limits are listed in `docs/database/SHARD_ROUTING.md`.
Next: owner decision before any real city move.

## Database platform: Home Services data ownership across shards (2026-12-29, branch `stage7`, local, not pushed)

Home V101: the primary shard owns company-level and person-level tables, other shards hold read copies sent by
`ReadCopySync` and refuse writes to them (503). A city whose companies share specialists with another city cannot move.
`ReadCopyTest` (two instances, two PostgreSQL 17,
HTTP) passes. Behaviour, enable order and limits: `docs/database/SHARD_ROUTING.md`.

Request routing and account deletion across shards were added later (section above).

## Database platform: request routing across shards (2026-12-29, branch `stage7`, local, not pushed)

Beauty: one instance serves every shard of the domain when `ZANGAR_ROUTING_PRIMARY_SHARD` is set (off by default).
Each endpoint declares its shard with `@Routed`, lists fan out and merge, workers run per shard, an unresolvable or
unavailable shard fails closed. `ShardRoutingApiTest` moves a city, uses it over HTTP as every role and reverses it on
two local PostgreSQL 17 servers. `CityMigrationTest` covers a crash in the middle of the switch. Local runs: db-routing
49 tests, Home 559 (1 skipped), Beauty 156, feature flags 29, no failures; complexity (base cdfbabc3), hardcode,
layering and architecture scripts exit 0. Nothing applied or deployed. Behaviour and limits:
`docs/database/SHARD_ROUTING.md`.

Not done: Home Services serves one pinned shard only and refuses two without a pin. Its partners work in several
cities, and partners, members, schedules and commissions are written through the API, so an owner decision is needed
first: which database owns them and how shards get copies (or a separate service). Also open: deleting retained source
copies (needs separate approval; a retained live copy can cause a false `consumer_time_conflict`), snapshot delivery,
and the `session_replication_role` privilege on the managed database.

## Database platform, stage 7: city move to a second shard and back (2026-12-29, branch `stage7`, local, not pushed)

Home V100 and Beauty V24 (catalog of tables, database write fence on city tables), platform V4 (sequence slot),
`CityMigrator` with resume/reverse, operator command `cityMove`, optional `ZANGAR_ROUTING_SHARD`. Source data is never
deleted. Local Testcontainers only; nothing applied or deployed. Runbook and open limits:
`docs/database/CITY_MOVE_RUNBOOK.md`. Before a real move: the items of the section above, the `session_replication_role` privilege on the managed database (unverified), cleanup of retained
copies.

## Beauty stream (2026-12-30)

Client package merged (#1036, main `02d12e0c`). QA-0001 fix in review: an unanswered direction switch is `503
direction_unavailable`, not `feature_disabled`, and Beauty wakes the flag service in the background; retest on DEV after
deploy (`RETEST_REQUIRED`). Before the next PROD build set the repository variable `PROD_BEAUTY_URL`. Flags cannot be
changed on DEV until `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` is set on Home Services DEV.

## DEV rollout after #1032 (2026-12-29)

`main` 1cf3d8f5. Images: feature-flags `sha256:cef5faf6e937ec3669437b15b84a92020fe7f6554a0b52e3692a6dff449f3902`, Beauty
`sha256:bff9bfc17d12bcc32968d5bdc166058941a01c8a3ef9b549345580f51fb87c61`, Home Services
`sha256:96ae50e8bb4f625951728e2c7a93ba00f9c603c8fb78c906022d7e5e06c3fec1`.
Done: Feature Flags DB migrate (run 52577852010) and deploy (run 52578113638); both direction keys read `true` anonymously.
Neon restore branches: `pre-v20-v22-restore-point-2026-12-29` (Beauty), `pre-v88-v89-restore-point-2026-12-29` (Home
Services). Done after them: Beauty DB migrate (run 52580378537: V15, V20, V21, V22) and deploy; Home Services DB migrate
(run 52580381879: V85, V86, V88, V89) and deploy (run 52580834890). The Beauty deploy (run 52580830327) went live but its
smoke got 403 on `/api/v1/public/categories`; a few minutes later the whole smoke passed. Likely cause, not confirmed: no
cached flag right after start, so the fail-closed gate closed Beauty until feature-flags answered. Fix before PROD.
Blocker: `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` is not set on Home Services DEV, so nobody can change feature flags.
Client app: PR #1036.

## CI/CD reliability platform (2026-12-30, merged as #1039, main `acf22087`)

Verified: Gate V2 statuses on `main` and on open PRs; Control emulator smoke; Beauty DEV migration V23 and deploy
(runs 52677149121, 52677327464). Open: one iOS job on `main` waits for a macOS runner; `main` is not protected (owner
imports `.github/rulesets/main.json`); Control smoke runs an Impeller-off build. Details and next steps:
`docs/ci-cd/IMPLEMENTATION_STATUS.md`.

## Quality platform, first layer (2026-12-29, branch `claude/practical-wozniak-46l1bt`)

Added: API breaking-change gate, nightly quality report with flaky tracking, defect register and release gate,
Beauty cross-role lifecycle test, concurrency tests for Beauty and Home Services. Fixed booking-limit, cancel and
direct-payment races found by those tests, and the Home Services contract errors. Overview and remaining work:
`docs/quality/README.md`, gaps `docs/quality/QUALITY_AUDIT.md`, open defects `quality/defects.yaml`.
Merged (#1037, ae3155d); DEV state not checked. First nightly (run 52686559249): backend, apps and packages passed,
`python:scripts` failed on a stale reference count (fixed in #1056), gate `READY_FOR_DEV`. #1056 adds
`docs/quality/SCREEN_COVERAGE.md`: 321 screens with code, 12 never executed by tests in that run. Merged (#1056, b33e9c6).
Added tests for 10 of the 12 (applications, platform settings card, Pro linking); the other 2 are dead code (QA-0015).
They found QA-0014 (`setState` returning a Future, 36 places), fixed and guarded by `tests/test_flutter_set_state.py`.
Merged (#1057, a3b4881). DEV smoke on 4693fb3: Home Services cross-role API flow passed (run 52697822277), Beauty
read-only smoke passed (run 52697819925). App skips are opt-in screenshot captures; run locally with them enabled,
one Pro chat capture had rotted (fixed). The nightly now runs them. Next: UI-level cross-app E2E, performance baseline,
Quality Center view. Nightly 52711708745 on e06f006 passed with captures on (3976 passed, 0 failed, 22 skipped;
gate READY_FOR_DEV; DEV evidence not collected there); SCREEN_COVERAGE.md is from that run: 2 screens never
executed (CL-HS-049, CT-HS-019, the dead code of QA-0015).

Cross-app UI E2E (docs/quality/README.md): the order-number chain Client -> Business -> Pro -> Client passed end to
end on DEV on 2026-12-30 with order Z-100111: checkout (run 52763672137; the order was placed, then the emulator died,
so the run is red), Business confirm and assign (52767793704), Pro accept to complete (52768523997), Client completed
list (52769746206). On the way the script was fixed for the "New order" screen (#1077) and the numbered order card
(#1079). It is dispatched by hand, step by step; it is not part of the nightly.

Performance and reliability (docs/quality/PERFORMANCE.md): API lab repeated on 1ae12bd, order chain 100/100 (was 28/100);
nightly budget added. Fixed QA-0016..0020; open QA-0021..0024 need the owning streams.
Open P1: QA-0001 (Beauty answers "disabled" to guests while the flag service sleeps).

## Client marketing features (2026-12-30, branch `claude/adoring-bohr-5ow8dy`)

Client app only: referral screen, three client events and the
`referral/code` attribution touch. Widget tests and captures only; not DEV verified. No promo code entry until the
owner decides who funds a discount (payment ignores it). API gaps: no list of the customer's reward codes, no tracked-link format.

## Marketing wave 2, part 1: AI agent registry and mock providers (2026-12-30, branch `claude/adoring-bohr-5ow8dy`)

Wave 1 is merged (PR #1034, squash 6b94890c). This part adds 13 draft-only marketing agents with an AI Tower port and a
DEV mock adapter, and mock ad and message providers with dry runs. No migration, no real model, sending or ad account,
no money spent, nothing deployed. Limits: agent task results live in memory; no approve step for agent drafts; WhatsApp
has no consent channel; these need a migration numbered after V96 (PR #1050). Next action: get CI green and merge, then
content management, deep links and app-side events, Client and Pro screens (Client after PR #1036).

## Marketing & Growth platform, wave 1 (2026-12-29, branch `claude/adoring-bohr-5ow8dy`)

In the branch, extending the ADR-014 marketing module (no new service or database): marketing operator roles (V92),
budgets with owner spend confirmation and Emergency Stop (V93, real budget 0 KZT by default), automation engine (V94),
partner acquisition CRM and market intelligence (V95), growth analytics and company marketing API, Control screens,
Almaty launch plans (`docs/marketing/launch/`). Status per area: `docs/marketing/MARKETING_IMPLEMENTATION_MATRIX.md`.
Nothing deployed or verified on DEV, no real sending, no advertising provider calls, no money spent.
#1031 (Home Services V90/V91) and #1032 are merged and already in this branch.
Next action: get CI green on PR #1034 and merge. Then wave 2: AI agent registry and AI Tower contract, mock ad and channel
providers, content management, deep links and app-side events, Client, Pro and Business screens, Control analytics screens.
Owner decisions needed: promo discount settlement, partner-lead retention periods, data localisation before PROD
(see `docs/marketing/launch/LEGAL_REVIEW.md`).

## ZANGAR-CLIENT: audit fixes (2026-12-31, branch `claude/elegant-ptolemy-rzicjw`)

Merged: batch 1 (#1108), batch 2 (#1134), batch 3 (#1155), the price revision fix (#1166) and batch 4 with V3.1
Profile, Settings and My orders (#1174, `e91a97b`). Next PR: V3.1 Notifications and the shared V3.1 theme and
components on the account screens (582 passed, 46 skipped; not run on a device or DEV).
Client state, open findings and owners: `docs/production/client/AGENT_STATE.md`, port matrix `V31_PORT.md`. Account
deletion still ignores Beauty and must be fixed before execution is switched on. Next action: merge that PR, then the
next V3.1 frames, My orders on the V3.1 theme and the shared tab bar.

## Security & Trust, hardening batch 1 (2026-12-29, branch `claude/vigilant-bohr-xih88j`)

Audit and status: `docs/security/`. Fixed the findings listed in `SECURITY_AUDIT.md` (apps session handling, Home
Services authorization and limits, actuator, Control Web logout, CI signer pinning, Guava). Not deployed. Session revoke
is tested against a stub only. The deploy and database workflows now refuse images signed from other branches.
Next action: merge, then the platform modules (security events, incidents, fraud rules, Control screens) and company
member removal, numbering Home Services migrations after PR #1034.

## Database platform, stage 8: Control "Database Infrastructure" (2026-12-29, local, not pushed)

Read-only Control section (shards, city routes, migration history, registry changes; RU/KK/EN, light and dark, fails
closed) over the registry API, plus `GET /control/shard-registry/migrations` and an off-by-default BFF pass-through.
Grants scripts now include `shard_migration`. No design reference; captures use test fixtures. Local evidence: feature
flags 29 tests, BFF 20, Control `flutter analyze` and tests green. Not deployed, nothing configured. To switch on later:
deploy feature-flags, list readers in `ZANGAR_REGISTRY_READERS`, set `ZANGAR_FLAGS_URL` on the Control web
service. Open: metrics and alerts of stage 8 are not part of this change.

## Database platform, stage 6: router wired, one shard per domain, OFF by default (2026-12-29, local, not pushed)

Home Services and Beauty compile `platform/db-routing`; `ZANGAR_ROUTING_ENABLED` is false by default and nothing is
enabled, applied or deployed. No new domain migrations. Docker build context of both services is now the repository
root. Details and enablement order: `docs/database/SHARD_ROUTING.md`. Next (stage 7): a second shard on a DEV copy
needs fence triggers on city tables (`zr_guard_table`, needs `city_id` NOT NULL), routing of city-less queries and jobs,
and a way to register cities and deliver snapshots (open owner decisions).

## Database platform, stage 5 (part 1): shard registry and its owner (2026-12-29)

The registry schema of `platform/db-routing` is now part of `platform_db`, migrated and served by `services/feature-flags`
(ADR-024 amendment). Local evidence on PostgreSQL: Feature Flags 28 tests, routing library 44 tests, DR drill passed.
The Docker image was not built (only its build layout was checked with Gradle); CI must build it. Nothing applied or
deployed, no registry data, no service wired to the router. Order for DEV later: new image digest, then Feature Flags DB
workflow, then deploy. Open owner decisions: who may read the registry (`ZANGAR_REGISTRY_READERS`, empty); how domain
services receive snapshots (HTTP endpoint and service authentication); signing keys (per domain, later asymmetric); how
countries, cities and shards get registered; whether to rename the service. Global entities are not moved (rest of stage 5).

## Integration package, PR #1032 (2026-12-29)

Merged into `claude/intelligent-goodall-pdmoqr`: Beauty backend (V20-V22), direction switches, Beauty and Home Services
Design V2 in Business, Pro and Control. Fixed after CI: the Beauty migration job did not exit (schedulers).
Local checks: Business 318, Pro 419, Control 452 Flutter tests, repository 206, quality gates, all passing.
Still open: Client app (branch `claude/beauty-client`, next PR); DEV rollout (Feature Flags image, DB, deploy; Beauty DB
migrate and deploy; Home Services deploy); Control web needs `ZANGAR_BEAUTY_URL` and `ZANGAR_FLAGS_URL`, the APK needs
`FLAGS_URL`; cross-app E2E on DEV; visual gaps listed in `docs/evidence/`. Database stream uses Beauty V23 and above; V16-V19 stay unused (V20-V22 are on main).

## Direction switches (2026-12-29, local branch `claude/direction-flags`, on top of `claude/beauty-backend`)

Feature-flags V2 seeds `beauty.enabled` and `home_services.enabled` (on); both are evaluated anonymously; Home Services
enforces its switch for new business only (ADR-023 amendment, `docs/beauty/RUNBOOKS.md`). Committed locally, not pushed,
not deployed. Flag writes now need a subject in `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS`; Feature Flags Deploy copies it
from Home Services DEV. Tests locally: feature-flags 25, beauty 169, home-services 569 (1 skipped), repository 206, all
passing. The Home Services test context cache is capped (`spring.properties`): the suite filled the 512 MB test heap. Next action: review and merge, then Feature Flags Image, DB (`migrate`), Deploy,
then Beauty and Home Services Deploy (their workflows set `FEATURE_FLAGS_URL`), then verify an off/on toggle on DEV.

## Beauty full integration (2026-12-29, branch `claude/intelligent-goodall-pdmoqr`)

Owner decision: first PROD release = Home Services + Beauty together, both P0 (`MASTER_STRATEGY.md`). No paid resources
without budget approval. DB platform work (ADR-024, routing, partitioning) belongs to the database stream: Beauty does
not change its migrations, ADR or routing.
In progress: shared `packages/zangar_beauty_api`, new Client references (`design/beauty/client/owner-2026-12-29/`,
`design/home-services/client/owner-2026-12-29/`), parallel streams Backend, Client, Business, Pro, Control in worktrees.

## Control operator permissions (2026-12-29, branch `claude/zealous-davinci-dkx1ic`)

Home Services Control operations now check the operator permission of ADR-016 (new `PARTNERS_MANAGE`, super_admin only),
pinned by `ControlPermissionMatrixTest`. DEV scripts that call Control use the granted fixture operator; on a fresh DEV run
device fixtures (creates the account), then the operator grant. Not deployed; the DEV scripts have not been run against DEV.
Before deploying to any environment, make sure each real operator has a `control_operator` row or is a bootstrap super admin.
Open: owner decision on which roles besides super_admin get partner onboarding; feature-flags Control endpoints have no
operator permission model; Control app does not yet hide actions the operator lacks.

Owner decisions (2026-12-29): no backups outside Neon for now; data localisation is deferred while the system is DEV only.

## Database platform: city decision for old orders (2026-12-29, local, not pushed)

Owner decided: moved services/companies do not move order history; unprovable old Home orders and their rows are
Almaty once (V91); new orders take the service city. Upgrade tests from seeded V86 data. Beauty needs no migration.
Not deployed; DEV counts unknown (V91 prints them as a NOTICE). Closed locally: Business no longer assumes `almaty`
for a company without a city (the owner picks one), and `POST /partner/services` rejects an unknown or inactive city
(422 `invalid_city`). Open: Beauty has no city directory, so salon registration accepts any well-formed slug.

## Database platform, stage 4: cross-boundary keys (2026-12-29, local, not pushed)

Home Services V90 and Beauty V23 drop the 9 foreign keys that cross a future database or shard boundary; application
checks, `cross_boundary_orphans()`, restore scripts and upgrade tests from seeded V89/V15 are in place. Builds on the
stage 3 branch. Not deployed. Details: `docs/database/CROSS_SHARD_TRANSACTIONS.md`. Open owner decisions: keep the
device purge trigger until stage 5; local `city` replica; rule for the 6 specialist/order co-location keys.

## Database platform, stage 3: city_id (2026-12-29, local branch `city-id`)

Expand step only: Home Services V89 and Beauty V15 add nullable `city_id` filled by triggers, with backfill,
`city_key_report()` and upgrade tests from seeded V86/V13 on PostgreSQL 17. Home V87 and Beauty V14 are unused: do not
add them later (strict ordering). Beauty V20-V22 belong to the Beauty integration; V23+ to the database stream. Not deployed; no DEV report yet. Open decisions: `docs/database/DOMAIN_OWNERSHIP.md`.
Next action: merge, run the report on DEV after the migration, check the V91 notice, before any NOT NULL. Owner decision (2026-12-29): undeterminable old
orders get Almaty (V91); new orders take the service city, never a default.

## Database platform, stage 1 (2026-12-29, branch `claude/zealous-davinci-dkx1ic`)

Owner request: multi-domain, geo-sharded database platform (ADR-024, `docs/database/`). State: `docs/database/CURRENT_STATUS.md`.
In the branch: ADR-024, table ownership of 144 tables with its test, performance audit, partitioning
(Home Services V86, Beauty V13), `platform/db-routing`. Also: backup/restore drill (`infrastructure/database-dr`, synthetic data only; no scheduled off-provider backups exist). Nothing deployed, no infrastructure changed.
DEV: the missing Beauty sequence grant was fixed by #1023 and applied (see P0.1 below). V86/V13 need a new image before the next DB run: the new grants files require the new functions.
Next action: finish stage 1 on this branch, then stage 2 (audit findings of high severity, security first).

## Feature flags platform service (2026-12-28, branch `feat/feature-flags-platform`)

`services/feature-flags` graduated from CI fixture to production platform service (ADR-023,
owner agreement in chat; fulfils ADR-008 point 8): Spring own-pipeline service, own database
`zangar_feature_flags`, fail-closed evaluation, Control list/toggle with append-only audit,
signed-image pipeline (`feature-flags.yml`, `feature-flags-image.yml`).
Beauty is the first declared consumer (`beauty.dependencies: [feature-flags]`): `/api/v1/partner/**`
is gated on `beauty.partner_cabinet` (seeded true) via `FEATURE_FLAGS_URL`; unset URL or platform
down fails closed with `403 feature_disabled`, control/public unaffected.
Local evidence: feature-flags `./gradlew test` 21 tests green; Beauty full suite 128 tests green
(gate stubbed on in tests). Not deployed: nothing migrated, provisioned or rolled out.
Next action: after this PR merges, scoped Terraform plan for the `zangar_feature_flags` Neon
database/roles and a free Render service (owner-approved apply), deploy the platform by digest,
then set `FEATURE_FLAGS_URL` on Beauty and redeploy Beauty — in that order, or the cabinet stays
disabled. Then verify signed-in: toggle `beauty.partner_cabinet` off/on from Control on DEV.

## Beauty multi-service (2026-12-28)

PR #1016 merged (e032122). DEV Terraform plan run 52282015885: 3 to add, 0 change, 0 destroy; Beauty database applied (run 52284504609, owner permission); Render service not yet planned.
PR #1017 merged (31b943b9): Beauty DEV run path, backend stages 1-3, the `pro` role grant, and `design/beauty/` references.
Beauty is running on DEV (`zangar-dev-beauty`, see PROGRESS); still needed there: `KC_*` and
`ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` on the service (until then `pro` stays pending and Control calls except
`/me` are 403).
PR #1018 merged (dde04d9, squash of a7756bf7): `packages/zangar_workspaces` and the Business Beauty salon cabinet on
real Beauty API data. All 27 checks green on the merged head, including required foundation-gate, registry, impact,
gitleaks and ci-gate (Architecture run 52287254633 attempt 2; iOS run 52287254670 succeeded on attempt 4 after the
business job was cancelled three times without acquiring a macOS runner). Not device-verified and not signed-in
DEV-verified yet.
State and next steps: `docs/production/beauty/PROGRESS.md` and `IMPLEMENTATION_PLAN.md`. Next action: take the
Business APK built from main dde04d9 and run the signed-in DEV capture of the Beauty cabinet, workspace switcher
included; then the missing Business calendar views, admin booking, blocks/breaks and specialist schedule.

## Beauty integration analysis (2026-12-29, branch `claude/intelligent-tesla-eo9orz`)

Analysis only, no code, schema or deployment change: `docs/beauty/` (start at its README). Beauty already exists
(service, database, DEV, Business cabinet). Found: runtime role cannot write appointment events (fix is in PR #1021);
deploying a main Beauty image before feature-flags closes the salon cabinet; partner/pro lists cap at the oldest 200;
account deletion and client blocks ignore Beauty. Checks: Beauty 133 tests, 0 failures on a copy; Flutter not run.
P0.1 done (2026-12-29): #1023 (`fdde937`) grants USAGE on `appointment_event_id_seq`; Beauty 134 tests, 0 failures.
DEV grants applied and checked by Beauty DB run 52485955820 (mode=migrate, deployed digest `75dc4b5f…`, no new
migration, no deploy). A booking on DEV itself is not verified: there is no salon yet (stage P0.3).
P0.2 in progress (2026-12-29): feature flags use `platform_db` (ADR-024). Owner approved; Terraform Apply run
52495461348 created Neon `zangar-platform-dev`/`platform_db`/`platform_migrator` and Render `zangar-dev-feature-flags`
(4 added). Added workflows Feature Flags DB and Feature Flags Deploy; Beauty Deploy now sets `FEATURE_FLAGS_URL`.
DEV verified: Feature Flags DB run 52496545369 (V1, grants, password), Deploy run 52496949854 (digest
`d6f5e7ef…`, https://zangar-dev-feature-flags.onrender.com, readiness UP, anonymous evaluation 401).
Remaining for P0.2 (needs owner decision): Beauty DB (migrate) and Beauty Deploy with a `main` image, which also
applies the partitioning migration V13 (#1021) to the DEV Beauty database; Deploy then sets `FEATURE_FLAGS_URL`.
Not verified: cabinet open and flag toggle from Control. Registry migrations already use `flyway_history_platform`.

## Client Design V2 — batch 1 (2026-12-28, branch `claude/sharp-clarke-k89wl2`)

Done on the branch, **not deployed, not screen-verified against the V2 reference**:
- References in `design/home-services/client/v2/`; plan and gaps in `docs/production/client/v2/`.
- Client: V2 palette, tabs Home/Services/Orders/Profile, Services hub, server-driven verticals (Home Services only), Home blocks.
- Home Services: V85 verticals + public/control API, favourites `lang` fix, order card payment state and unread count, public published reviews.
- Beauty: capacity/double-booking fix, multi-service visit, public salons and reviews, favourites, direct payment (V8).
- Terraform: `zangar_beauty` database in its own Free Neon project (database per domain); plan scope guard widened to it.
- Multi-service plan: `docs/production/beauty/`.

Local evidence: client analyze clean, 495 passed / 32 skipped (catalog, orders, checkout goldens regenerated for the new palette);
zangar_design 71 passed; Home Services 505 and Beauty 86 tests, 0 failures (reported by the agents that wrote them); layering,
hardcode, architecture and complexity gates exit 0.

Next: after merge run `terraform-plan` (environment `dev`, `home_services_free=true`), check it only creates the three Beauty
resources (project, role, database), then `terraform-apply`. Before deploying Home Services: migrate V85 and re-run `runtime-grants.sql`. Beauty has no
Render service or deploy workflow yet. Client: Beauty screens, unified orders, checkout/tracking/review per the follow-up
references, captures against V2.

## Order chat client ↔ specialist, 2026-12-27
- Branch `claude/magical-ritchie-yxrgb6`: V84, Home Services `orderchat`, `packages/zangar_chat` (Client, Pro), Control read-only view (`CHAT_REVIEW`, case and audit). See [plan and contract](docs/engineering/chat/ORDER_CHAT.md), ADR-022.
- Local evidence and open checks: readiness table in the plan. Screenshots (test fixtures): `docs/client/chat/`.
- Merged as `16b93d4e` (#1014). DEV: image `sha256:cb4c715fbc652d02c94bc559819295e16d20d88d76cd543558a41876815bfe68`, migrate run 52166447578 (V84), deploy 52166637235, smoke 52167211585, all green (the smoke does not exercise the chat).
- DEV APKs from `16b93d4e` given to the owner: Client 52165770091, Business 52165769983, Pro 52165770047, Control 52165769993 (its emulator smoke failed when the emulator dropped; re-run once).
- Not Production Ready. Next: owner's two-device check; Control Web on `deploy/control-dev` does not have the chat view yet (needs the owner's go-ahead).
- Found, not changed: the Pro job screen cuts off «Открыть навигатор» and «Позвонить» at 400 dp.

## Realtime (WebSocket/STOMP) for Home Services, 2026-12-27
- PR #999, branch `claude/magical-ritchie-yxrgb6`: backend (V83, `/ws`, replay, specialist location), `packages/zangar_realtime`, wiring of all four apps, Control BFF relay. See [plan](docs/engineering/realtime/PLAN.md), [runbook](docs/engineering/realtime/README.md), ADR-021.
- Local evidence: Home Services 493 tests, package 12, Client 491, Business 288, Pro 384, Control 430, BFF 18; quality gates and `tests/` green. CI result: see the PR.
- Merged as `b72dca9` (#999); smoke and logging follow-ups #1002, #1003, #1004, #1006.
- DEV: V83 migrated, Home Services deployed, realtime smoke 52132810495 passed; all four Android apps signed in and opened a socket. Runs, digests and limits: stage 5 in the plan.
- Not Production Ready. Not verified: live refresh seen between two apps on screen, Control Web, location UI screenshots, physical devices and GPS.
- Control Web redeployed with the owner's go-ahead: main merged into `deploy/control-dev` (`053558a6`, same tree as main `669f2bbe`), Render deploy `dep-dcokagrtqb8s7383qiig` live. Checked: page 200, sign-in redirects to Identity, `/ws` and `/control/session` 401 without a session. Signed-in web not checked.
- DEV APKs from main `8613c4b` given to the owner for a phone check: Client 52139936443, Business 52139936360, Pro 52139936514, Control 52139936352.
- Next: owner's phone results; drive one order through the Pro app (`verify_pro_lifecycle`) with the Client open and capture the location card.

## Mobile device integration

Local Flutter 3.50.1 analysis passed for all four apps. 20 focused Flutter tests, 93 Client regressions, 32 Control navigation tests, 29 Pro tests and 38 push tests passed. Python ran 164 tests with one skip. No deployment. Merged #997 as 7db48ba with green CI on 85b8035 including four Android and iOS smoke tests. All 45 DEV capture guard tests passed locally. #1000 merged as af8da15. Android 14 Control passed 52121827178. The other apps passed the permission check but timed out on the warm inbox route. #1001 merged as 8613c4b. Client warm and cold and Control settings passed. Business and Pro warm passed before emulator loss. #1010 (669f2bb) stopped before selecting a photo on an existing avatar. Repeat recovery with the comparison guard and cold intents for Business and Pro.

See [device capabilities](docs/roadmap/device-capabilities.md). After #995 merged (cd47233), verify recovery on physical Android and test role routing through the existing #990 lock. Verified hosts remain unset until signing and association files are available. Calendar, shortcuts, guest category cache and foreground order stages still require device checks. No release approval.

## Biometric app lock for all four apps, 2026-12-27
- Owner confirmed passkey works on a real Samsung. Passkey and Keycloak code, realm and image are unchanged.
- New shared package `packages/zangar_app_lock` (local_auth plus a small native enrolment marker): one-time offer after sign-in, unlock on start and after 2 minutes in the background, on/off in Profile -> Security, RU/KK/EN, light/dark. Details and limits in its README.
- Design: `design/verification/app-lock/`, `client/screen-38-security-biometrics/`, `pro/screen-73-security-biometrics/` (statuses not raised).
- NOT verified: real fingerprint / Face ID on a device, any iOS run (CI only compiles), Android recents thumbnail is not hidden.
- Merged as `64b91fd` (#990). Main APK runs: Client 52087314105, Business 52087314153, Pro 52087314141, Control 52087314092, all green. DEV sign-in on the emulator from these APKs passed: 52089105609, 52089112669, 52089119814, 52089126842 (the emulator has no biometrics, so no offer or lock appears there). No server deployment is needed.
- Next: owner checks the DEV APKs on the Samsung (turn on, restart, cancel, wrong finger, add a fingerprint, log out).

## Client Home redesign and Control Home management, 2026-12-26
- Branch `claude/eager-davinci-oic9rp`: Home Services V82 (home blocks, management API, special offers, cache), Control «Управление главным экраном», Client Home to `design/home-services/client/home-2026-12-26.png`.
- Local: Home Services `gradlew test` green; Flutter Client 459, Business 279, Pro 360, Control 423, design 70 tests, 0 failures; quality gates and `tests/` green. Client order goldens updated for the new bottom bar.
- A special offer is a real price cut on a fixed-price service, funded by the partner (Control requires the agreement note). Promo codes are still not applied to payments.
- Merged: #986 (feature), #992/#993 (DEV capture of the whole Home), #994 (one section header height, Control section capture).
- DEV (2026-12-27): Home Services image `sha256:8d5a18f8e30477117a498b47f6bbf43b8b30d6d2295ba250381329912ec868ac` (from 9ac9db5); migrate run 52075797667 (V82), deploy 52075984633, smoke 52076717436.
- DEV screenshots: guest Client Home, whole screen, light and dark, run 52104306049 (APK run 52102430486, main d20d0c1); Control «Главный экран» blocks tab, light and dark, run 52104308169 (APK run 52102430497).
- Curated DEV content (2026-12-27): workflow `Home Services DEV Demo`, mode `curated` (#1005, #1007), run 52133005831: one Almaty seasonal collection and one 10% offer on the demo «Установка кондиционера» (25 000 → 22 500), 60 days. Made through the Control API as the DEV Control test operator; switch off in Control.
- Applied without a release: guest capture 52133182846 with the unchanged APK (52102430486) shows both new blocks, light and dark.
- Not verified on DEV: signed-in Home (order again, personal blocks) — the emulator went offline right after sign-in in runs 52079358697 and 52080420057; editing through the Control app's own screens (only the blocks tab was opened). iOS is checked by CI build and launch only.
- Next: capture the signed-in Home.

## Passkeys for Client, Business and Pro, 2026-12-26
- Cause found: native SMS sign-in left no browser session and nothing started registration; Client also looked for credential type `webauthn` instead of `webauthn-passwordless`; "sign in with passkey" only opened the phone form.
- Built: Keycloak `zangar-passkey-entry` step and `zangar-passkeys` endpoints (handoff, list, delete), realm flows `-v2`, Keycloak image 26.8.4, SDK methods, one-time offer after sign-in (once per account and device, also for an already signed-in user), Profile -> Security in all three apps, passkey sign-in button. Control unchanged.
- Local evidence: `tests/e2e/passkey_app.js` and `passkey.js` pass on a real Keycloak with a virtual authenticator; Flutter tests Client 452, Business 279, Pro 360, Control 387, shared packages pass. Design: `design/verification/client/screen-39-passkeys/`, `design/verification/pro/screen-74-passkey/` (status not raised).
- Merged as `9c9e97a` (#984). DEV only: Identity image `sha256:3eeb6667…ad61999` deployed (run 52029873126), realm applied (run 52030660685, 62 changes; check 52031267308 IN SYNC), Home Services `sha256:6f5fd65e…1d591af9ac1` deployed (run 52029891569, previous `sha256:380e28c8…279594`); Identity smoke 52031633068 and Home Services smoke 52031634961 passed.
- DEV passkey check (virtual authenticator, includes the 5-minute stale session) passed: Client 52031644586, Business 52032555436, Pro 52032557074. It removes the passkeys of the fixture account it uses. Client APK signs in on the emulator (run 52033568672).
- NOT verified: a physical Android/iOS device (real fingerprint / Face ID), the offer and Security screens on a device (the CI emulator has no screen lock, so no offer appears there).
- Owner check: DEV APKs from main runs 52028766893 (Client), 52028766938 (Business), 52028766960 (Pro); DEV sends no SMS, sign in with a fixture number and the owner's test code.
- Do not run `home-services-dev-device-login.yml` as it is: the repository is public and the script prints the code for `+77019990001`, which is now the constant DEV test code (not masked in that job). Fix before the next use.
- Done 2026-12-27: the owner checked the passkey on a real Samsung.

## Hardcode audit follow-up, 2026-12-26
- Merged: #973 `11462ef` (OTP 5 per phone per hour, bounded DEV elevation, OTP SMS RU/KK/EN), #974 `cb8a70a` (Client city, push channel languages and `ui_locales`, Android release signing, iOS runner recovery). #975 carries versions, city time, DEV URLs in `.github/dev.env`, input limits, `prod` mock refusals and the emulator smoke retry.
- Identity DEV deployed from `11462ef` (run 51941368740, previous digest `sha256:da5b0d1e…2715bf`); OTP limits restored to the base 5 per hour, drift check IN SYNC.
- DEV city data checked read only: nothing provably wrong, nothing written.
- Open owner actions: audit report "Open items" (Android keys, TestFlight secrets, real call/invite and AI providers).
- #975 merged (`625201c`). Home Services DEV deployed from it (run 51954916709, `sha256:380e28c8…279594`, previous `sha256:6feb1d61…19b70`), DEV smoke 51955834100 passed. Identity DEV image `sha256:2090e63a…d7ab09c3`.
- DEV E2E (APKs from `625201c`): Client city 51956125803, Pro sign-in 51957220142, Control sections 51959145896 and the Pro lifecycle 51986135290 passed. Client checkout placed orders Z-100085/Z-100088 (one row each in the DB), but the emulator died before the after-restart step, so that step is unverified. Business `verify_business` still loses the emulator after the today summary step (same before this work).
- E2E script and fixture fixes: #976–#981.
- Owner asked to merge all open PRs: Dependabot #961–#963, #965–#971 merged; #964 conflicted and was replaced by #982 (checkout v7.0.1). Nothing from these was deployed; action bumps in deploy, Terraform and image-publishing workflows were not all exercised.
- Follow-up (done in #984, image and SPI both 26.8.4): Keycloak image was 26.8.2 (`platform/identity/keycloak/Dockerfile`) while the SMS SPI now compiles against 26.8.4, and its `build.gradle` says they must match; `micrometer-core` 1.18.1 (compile only) may be newer than what Keycloak ships. Align and test before the next Identity deployment.

## Hardcode audit, 2026-12-26
- Report and open owner decisions: `docs/engineering/hardcode-audit/README.md`; rules and CI gate: `docs/engineering/HARDCODE.md` (`scripts/hardcode_quality.py`, no baseline).
- Behaviour change: Business now sends the company profile city with a new service instead of always `almaty`. Check DEV data for services created earlier.
- Local: Home Services 463 and Beauty 64 tests; Client 446, Business 279, Pro 358, Control 387 Flutter tests, 0 failures. Nothing deployed.
- Merged as `1b4f639` (#960), all PR checks green on its head. Next: owner decisions listed in the audit report; deploy to DEV only on the owner's request.

## Backend role-aware modular monolith (ADR-020), 2026-12-25
- Home Services and Beauty restructured into `<module>/{api/<role>,application,domain,infrastructure}`; see `docs/engineering/BACKEND_MODULES.md` (matrix, metrics, limits). New gate `scripts/layering_quality.py`.
- Local: Home Services 461 and Beauty 64 tests, 0 failures. OpenAPI and handler mappings (authorization, status) identical to `bd77cdb`. No migrations, no Flutter changes.
- Merged as `e4b6957` (#955); all four Flutter app pipelines passed (analyze, tests, APK, emulator smoke). Home Services deployed to DEV (run 51841566961, `sha256:2b2f75bd…a92afb`, previous `sha256:c96a6086…fef6f`); DEV smoke run 51842168168 passed. Beauty is not deployed anywhere.
- Found, not changed (behaviour preserved), needs a separate fix: promo reservations are never redeemed on payment or released on order cancellation (`PromoService.redeemOrder/releaseOrder/reverseOrder` have no lifecycle caller); posting a specialist support message is not transactional, so a rejected photo can leave the message saved (read from code, not reproduced).
- Fixed after that: every cancel, decline and auto-decline releases the order's promo reservation; a specialist support message with a rejected photo is rolled back. Merged as `d7760ba` (#957) and deployed to DEV (run 51845440238, `sha256:6feb1d61…19b70`, previous `sha256:2b2f75bd…a92afb`); DEV smoke run 51845822817 passed. Reservations of orders closed before this fix stay reserved.
- Next: owner checks the four DEV APKs on a phone; promo discount in payments still needs the settlement decision (matrix 4.3a); for now payment releases the reservation and a paid order rejects a code (`promo_order_paid`).

## R11 — Restore Pro order captures

Both opt-in Stitch tests failed on 057c718 because the shell starts outside Orders. Open the Orders tab, use the job back key and assert detail navigation in both themes. Both scenarios now pass and produce all six expected PNGs. Test file 94 → 106 lines, no production changes or golden updates. Analyzer clean.

## R6 — Client saved addresses

Moved the saved address model and HTTP contract out of the shell. HttpAddressApi uses the existing authorized transport. Cache and PUT share one field mapping, with the ID retained only in cache and URL. HttpBackend 769 → 747 lines, address_book.dart 207 → 150, new modules 74 and 39 lines. Estimated CC 162 → 165 including delegations, weighted branches 70 → 69. Analyzer and 56 tests passed, including three new cases for denied access and payload parity. Gate reports 27 size exceptions, zero cycles and zero boundary violations. Continue reducing HttpBackend by feature.

## R8 — Isolate Pro job transport, support and photos

Jobs API 737 → 391 lines. Extracted the contract, authenticated transport, photo operations and support requests. Disputes and support share message reads and writes. Preserved all 28 HTTP method and route pairs, payment fields, response handling and notification read semantics. Size exceptions 27 → 26, cycles and boundary violations zero. Estimated CC 68 → 85 including delegation, weighted branches 29 → 28. Four new tests cover denial across 13 operations, message retries and idempotent creation. Analyzer clean. In isolation 389 passed with two pre-existing opt-in capture failures reproduced on 057c718. With #953 all 391 passed and six Pro captures matched byte for byte.

## R10 — Separate Home and service detail widgets

Split Home (422 lines) and service details (439) by responsibility behind compatible exports. Largest module 258 lines. Shared the favorite token and retained the 48 dp touch targets from #889. Estimated CC 73 → 73 and weighted branches 47 → 47. Four repeated windows contain punctuation only. Both analyzers clean, 66 design tests including goldens and 51 Client tests including accessibility passed. All 16 Client captures match byte for byte on 0c4a957. No golden updates.

## R9 — Control section navigation

One ordered enum now holds the 14 sidebar keys, labels and icons. Mobile selection filters the four primary sections once. Existing screen access checks and navigator indices are preserved. control_shell.dart 799 → 632 lines, control_section.dart 93. Estimated CC 44 → 47, weighted branches 31 → 32, repeated windows 4 → 4. Analyzer clean. 21 tests passed including two new tests for unique entries and all eight capability combinations, back navigation and the desktop 403 golden. All ten capture tests passed with byte-identical PNGs. Sidebar presentation remains in the shell.

## Pro — working order and photo preview, 2026-12-25
- #939 merged: details and photo cards on the in-progress order (screen 33 stays not passed: photos below the first screen).
- Screen 49: several gallery photos per pick, preview with counter, arrows and thumbnails; no caption (no API field). Headless evidence only.
- Next: DEV capture and a device check of the multi-photo picker; screen 33 first-screen fit.

## R10 — Separate phone input parsing, editing and flag rendering

Reduced phone_field.dart from 379 to 177 lines. Pure country and number rules no longer import Flutter. The formatter and controller retain private state in one module. Public imports, dial rules, OTP and authentication flow are unchanged. Estimated CC 67 → 67, weighted branches 87 → 87 and repeated windows 0 → 0. Analyzer clean and 24 tests passed with the committed lockfile. Both Client shell tests passed and 16 light and dark captures matched byte for byte.

## External navigation in all four apps, 2026-12-25
- `packages/zangar_maps_launcher`: 2GIS, Google Maps, Яндекс Карты/Навигатор, Apple Maps by deep link; sheet, remembered navigator (settings), web map or copy-address fallback. Only backend coordinates leave the app. ZANGAR (KUNDE) in-app maps unchanged. ADR-010 update.
- Android wired in Client, Business, Pro (replaces the Google-only directions channel), Control. Local: all analyze clean; tests Client 421, Business 253, Pro 317, Control 363, package 11; architecture and complexity gates pass.
- Not verified: any device or emulator run with real navigators, APK build locally, design-reference comparison (the new buttons are additions the references do not show).
- iOS: `LSApplicationQueriesSchemes` added to the four apps; Pro's Swift `DirectionsChannel` removed. Built only by the `iOS build` workflow, never run with real navigators.
- Contract gaps: client `OrderCard`/`OrderDetail` have no coordinates (details screen reads the booking request); partner/business profiles have address only.
- Owner: Yandex opens only 5 unsigned links per device per 24 h; an access key (signed on the backend) is needed for more. Yandex data terms for staff use need legal review (package README).

## R6 — Isolate Client catalog search requests

Moved three search queries into CatalogSearchQueries (49 lines) using the existing authorized transport. HttpBackend 795 → 769 lines. Preserved URL order, pagination, filters and shared favorite writes. Weighted branches 40 → 40, estimated CC 123 → 127 including delegation and the shared GET method. Extracted a shared denial fixture and added two tests covering 401 and 403 with correlation IDs across all tabs. Analyzer clean and 46 tests passed across search, security, backend and favorites.
## Control — finance, disputes and administrators lists, 2026-12-25
- #928 (lists follow refs), #932 (audited operator CSV export, dispute amount), #938 (amount on the phone dispute card) merged.
- DEV: service image from 86825629 migrated (run 51722702445) and deployed (run 51722930106). Phone captures: 51670670798 (after #928), 51722702549 (administrators «Export» button), 51726712425 (amount on the dispute card, APK 51723791992).
- Not verified on DEV: the export download itself (the capture does not tap it; covered by `OperatorAdminsApiTest` in CI, and the DEV endpoint answers 401 without a token); wide layouts.
- Next: remaining DESIGN_MISMATCH screens in `docs/production/control/SCREEN_STATUS_MATRIX.md`, then the a11y and KK/EN pass.

## iOS for the four apps, 2026-12-24 (PR #927)
- Native iOS projects, iOS push (Home Services V80 + `zangar_push`), parity fixes, `iOS build` and TestFlight workflows. Status per app and evidence: `docs/mobile/IOS.md`.
- All four apps: unsigned release build and simulator launch passed (run 51665701727). Nothing signed, uploaded or run on an iPhone.
- Blocked on owner: `docs/mobile/IOS_OWNER_ACTIONS.md` (Apple enrolment, API key, signing key, app records, Firebase iOS apps, APNs key).
- Next: after the owner adds the secrets, dispatch `ios-testflight-dev.yml` and check the first upload; deploy Home Services with V80 to DEV before testing iOS push.

## Client — new profile and settings references, 2026-12-24
- Both screens rebuilt to `profile-2026-12-24.png` and `settings-2026-12-24.png`; new backend: phone and avatar on the profile, `/me/reviews`, account deletion requests (migration V79, new runtime grants). Evidence: `design/verification/client/profile-settings-2026-12-24/`.
- #921 merged and deployed to DEV (DB run 51649955666, deploy 51650487208, APK 51648842879). Profile and settings captured on DEV, system Back verified.
- DEV smoke 51663431622 and sessions run 51663434643 passed. Photo picking verified on the DEV emulator (run 51722473825, 2026-12-25). Open: deletion execution (owner decision); owner decisions in docs/production/client/BLOCKERS.md (deletion execution, promo discount, wallet, Plus).

## Direct Payment Mode (ADR 019), 2026-12-25
- Backend (migration V81, `zangar.payments.mode=direct` by default), OpenAPI 1.98.0 and all four apps implement direct payment to the business, 0% commission. Contract: `docs/payments/DIRECT_PAYMENT.md`.
- Merged as #943 (`6ac828c`). DEV: image `sha256:c96a6086…` (run 51778193000), V80 and V81 applied with runtime grants (DB run 51778890620), deployed (run 51779130654), DEV smoke 51779698834 passed.
- APKs from the merge commit: client 51778193065, business 51778193007, pro 51778193026, control 51778193080.
- Not verified: the payment screens against the DEV backend, on a device or captured on DEV; no owner reference exists for Business payment screens.
- Next: DEV capture of the payment screens in the four apps (`dev-app-login-capture.yml`).

## Business — employee tabs and DEV capture, 2026-12-24
- #919: employee profile in four tabs (ref 56, owner decision). #926/#931: DEV capture follows the tabs and takes team screens right after orders.
- Seen on DEV (APK 51648843220): orders list (run 51661203179) and team list (run 51667012880). Employee profile and tabs are NOT verified on DEV: the emulator disappears about 4 minutes after boot in every Business run (RenderThread segfault seen in one; cause not established; pinning 36.4.10 did not help).
- DEV run 51725432349 (APK 51723113801): the long name «Линк Специалист DEV» is shown in full in the team list (English UI, so the Russian search/add captions are checked locally only). The emulator disappeared again before invite, statistics and the employee profile.
- Next: owner checks the tabs on a phone, or try another emulator GPU mode.

## Business — screen review finished, 2026-12-24
- Refs 11-16, 18-20, 22-27, 32-40, 42-47, 56, 63 reviewed against their references and raised to DESIGN_LOCAL_VERIFIED (local headless harness only). No Business reference is left in DESIGN_IN_PROGRESS; kept deviations are in design/verification/business/MATRIX.md.
- Combined tree: analyze clean, 246 passed / 103 skipped, architecture and complexity gates pass.
- Next: DEV verification (blocked, emulator dies during the capture tour). No screen is DEV_VERIFIED.

## Business — finishing built screens, 2026-12-24
- Refs 53 (day view in the employee calendar), 30 (cancelled order with inline chronology), 48/50/54/68 (employee forms and orders), 41 (service statistics) and 06 (company information) finished against their references; local headless compares only. Local checks on the combined tree: Business analyze clean, 235 passed / 89 skipped, architecture and complexity gates pass.
- Statuses in docs/production/business/SCREEN_STATUS_MATRIX.md updated to DESIGN_LOCAL_VERIFIED where only minor deviations remain. No screen is DEV_VERIFIED.
- Next: remaining DESIGN_IN_PROGRESS screens; DEV verification still blocked by the emulator dying (see the capture status section below).

## Control — выкатка и DEV-съёмка, 2026-12-24
- Влиты: #902, #903, #904, #906, #907 (CI зелёный на слитых head).
- DEV: образ main `3bf5a481` (digest `sha256:8355205565…`), миграции V77/V78 и grants — DB run 51605998462, deploy run 51606313550 (оба success).
- Съёмка run 51607039081 (APK run 51604991607): 28 снимков секций. Admins не снят: пункт скрыт в меню у аккаунта без прав (`access.showAdmins`); Finance и Disputes — «недостаточно прав».
- Не сделано: сравнение новых экранов с референсами не проводилось, статусы не повышены. Экран заказов и широкие (desktop) таблицы этим прогоном не проверены.
- B-RBAC-DEV снят: с разрешения владельца выдана роль `super_admin` тестовому DEV-аккаунту (run 51634731993, отзыв `mode=revoke`). Захват run 51636212760: Finance, Disputes, Administrators открываются с данными; с референсами не сравнивались.
- Следующий шаг: раунды сравнения по DESIGN_MISMATCH, начиная с секций из этого прогона.

## Control — состояние на 2026-12-24
- Влиты #881–#883, #887, #888, #895, #898; DEV backend задеплоен (digest sha256:246a2b17…, DB run 51517233110 применил недостающие runtime-права).
- DEV-захват разделов: run 51520168657. Ни один экран не DEV_VERIFIED.
- B-RBAC-DEV (снят 2026-12-24, см. выше), B-BANNER (запись баннеров) — решения владельца.
- Следующий шаг: попарное сравнение слотов с референсами по этим снимкам (light и dark), затем исправления; после снятия B-RBAC-DEV — захват финансов, споров и администраторов.

## Pro screen-by-screen programme (started 2026-12-21)

Plan, matrix, current screen, criteria, blockers and history: [docs/production/pro/](docs/production/pro/). Baseline re-verified on main b9164dc: `flutter analyze` clean, Pro suite 61 passed / 26 skipped (Flutter 3.50.1 installed locally from the official repo; no Gradle/JVM work). All 88 matrix rows were re-set to AUDITED; old DESIGN_* statuses are only carried over, not trusted.

Process (2026-12-21): one PR per section of 5-10 screens, one commit per screen, CI once per section (see docs/production/pro/SCREEN_MASTER_PLAN.md). Screen 1 Splash: VISUAL_VERIFIED (ribbon mark redrawn from the reference, layout/ground to the reference, dark-theme wordmark fixed; 70 passed / 27 skipped, analyze clean). Evidence `design/verification/pro/screen-01-splash/`. Not device/DEV verified. Client programme runs in PR #739; Business/Control untouched.

Section A (entry and access, PR #742): VISUAL_VERIFIED screens 1, 2, 3 (own OTP page, 6 cells from the server challenge), 5, 6, 8, 9 (full-screen `ProAccountPage`, shell hides bars); screen 4 NOT_APPLICABLE (no screen/reference, Keycloak creates the account); screen 7 MERGED_INTO_5 (same 403 `not_a_specialist`). Evidence in `design/verification/pro/screen-0N-*/COMPARISON.md` (headless 450x800 renders, 2-4 rounds each; not device/DEV captures). Navigation work (owner requirement 2026-12-21): central fixes (shell back chain Home-only exit, OTP back, `ProUnsavedGuard` on 6 forms, Orders segment/filter memory, push queue/dedupe, session-expiry popUntil), `docs/production/pro/NAVIGATION_MAP.md`, criterion 13 in SCREEN_ACCEPTANCE_CRITERIA, `test/navigation_test.dart`. Checks on merged main+branch: Pro analyze clean, 85 passed / 27 skipped; phone_signin 23 passed; Client 315, Business 140, Control 108 passed, all analyze clean. Not run: Gradle/APK, DEV capture (no JVM, release gates). Next exact action: PR #742 out of draft, CodeRabbit + required CI, merge (squash) when green, then DEV verification via the existing capture workflow after an APK run on main; then section B (screen 10 Dashboard). Open navigation items: see NAVIGATION_MAP 'Open items'.

Section A merged in #742 (7199a4c). Section B (home and availability, screens 10-15) on branch claude/awesome-euler-qtjbbv: VISUAL_VERIFIED 10, 12, 13, 14, 15 (2 rounds each, evidence in design/verification/pro/screen-1x-*), 11 MERGED_INTO_10 (second Home header variant; first variant wins). Changes: Home quiet next-order card; banner + detailed card only with assigned order + unread notification (counters hidden then); unavailable Home is the ref-13 state page; redrawn calendar illustration; availability screen sizes; notification chips fit 450 dp. Evidence is headless render, not device/DEV. Next action: merge the section B PR when CI is green, then section C (Orders, screens 16-23), starting at screen 16 (Все заказы).

Section B merged in #749 (fb4706d, screens 10-16). Section C (orders, screens 16-23) on branch claude/awesome-euler-qtjbbv: VISUAL_VERIFIED 17, 18, 19, 20 (16 merged with B); 21, 22, 23 only DESIGN_LOCAL_VERIFIED (one compare round, no change; raise only after a second compare round with a real delta). Headless evidence, not DEV. Next action: merge the section C PR on green CI, then section D (order lifecycle, screens 24-38), starting at screen 24 (Детали активного заказа).

Section C merged in #756 (76bc2af). Section D (screens 24-34, order lifecycle) re-audited on branch claude/awesome-euler-qtjbbv: all DESIGN_LOCAL_VERIFIED after one compare round with no code change (27 MERGED_INTO_26). Evidence in design/verification/pro/screen-24..34. Raising any of them needs a second compare round with a real code delta (e.g. flatten cards to the mock's single list, add real map tiles in captures). Next action: merge the section D PR on green CI, then section E (screens 35-37: problem, reschedule request/result), then F (estimate 38-45).

Section D merged in #798 (4805478). Section E (35-37) on the branch: 35 densified (DESIGN_LOCAL_VERIFIED, 2 rounds), 36 re-audited, 37 BLOCKED_BY_BACKEND (no structured reschedule decision in API; see BLOCKERS.md). Next action: open section E PR, then section F (estimate 38-45) starting at screen 38.

Section E merged in #799 (f4983e7). Section F (estimate 38-45) on the branch: 38-41 re-audited (DESIGN_LOCAL_VERIFIED); 43-45 got a new EstimateDetailScreen (opened from the estimate tile) built on real estimate data, 2 rounds, DESIGN_LOCAL_VERIFIED; 42 not reviewed (no capture). Absent by API: estimate number, sent/approved time, rejection reason, client comment. Next action: merge the section F PR on green CI, then section G (photos 46-52), H (completion 53-55).

Pro parallel-agent batch (2026-12-22/23): merged #833 (photo grid + 20 cap, schedule badge, disputes list) and #839 (schedule 56/58 headings + plural count, photo upload queue/error modal/add tile 50-52, code-drawn state illustrations 81-87, ProShell navigation flow tests + availability unsaved guard, layout sweep test 16 screens x 18 variants). Next PR (on branch): screen 77 support create (category card, N/1000 counter; Тема/Вложения absent - no contract field / no pro photo endpoint), screen 70 real app-settings screen (version from `--dart-define=APP_VERSION`; Геолокация/Фото/Офлайн omitted - no permission_handler/feature), round 2 for 53/54/55/61/62/65, reviews 320 dp overflow fix. All screens remain AUDITED/DESIGN_LOCAL_VERIFIED (none DEV_VERIFIED). Pending: backend `DELETE /pro/jobs/{id}/photos/{photoId}` committed locally in a worktree (not compiled: Maven 429 + no Docker; CI is the check) to be opened as its own small PR; layout-sweep extension agent (disputes 320 dp overflow, support search tooltip, more screens) was cut off by a rate limit and can be resumed. DEV capture for role=pro: script fixed through code-screen detection (#820/#823/#833) but runs 51159356071/51230792723/51231607403 show the Pro APK answering "No connection to the server" on the phone form while the DEV identity `zangar-native-auth/otp/request` answers 200 for client zangar-pro when called directly - cause unknown (emulator-side; needs logcat of the Pro APK); Pro DEV verification stays BLOCKED until diagnosed.

Pro round-2 batch (2026-12-23): profile 66-69/71-75 (green band scaffold, grouped profile list, Сохранить on theme, passkey subtitle), orders 24/25 (slot duration, cancelled banner + back button), estimate 38-45 (line tiles with menu, real tables on detail, order link card, preview polish), layout sweep guards 40 screens with no recorded failures. Statuses unchanged (headless compares only; none VISUAL_VERIFIED/DEV_VERIFIED). Open: photo delete needs owner decision (BLOCKERS row 38); Pro DEV capture 'No connection' diagnosis; remaining big deltas listed per screen in COMPARISON.md (e.g. 24 single start-trip CTA, 29 map-above-card + action row, 73-75 need sessions/passkey APIs).

Pro round-2/3 batch B (2026-12-23): photo mosaic 52, month grid 56, work-schedule summary 59, read-only company schedule on 60; state screens 81-88 (title scale, jobs empty-state action, skeleton 88, unused art removed); disputes slot parsed (65), reviews/support/help/sign-out polish (61,64,76,78-80). Statuses unchanged (headless compares only). Open: photo delete (BLOCKERS row 38), Pro DEV capture 'No connection', 320 dp 'На проверке' badge wrap on review card, remaining per-screen deltas in COMPARISON.md.

Pro batch C (2026-12-23): a11y (semantics, headings, contrast fixes, ACCESSIBILITY.md), localization (plural helper, parity test, LOCALIZATION.md), state coverage (offline vs server error, refresh keeps data, STATE_COVERAGE.md), dark-mode audit (avatar disc fix, light-surface scan, DARK_MODE.md), screens 23/24/28/29/30 round 3 (single start-trip CTA, code-drawn trip art, route actions), DEV capture. Pro DEV sign-in: root cause of 'No connection' was a 25 s TimeoutException on the first OTP request (diagnostics from #861, run 51291903807); fixed by the Identity warm-up (#863); run 51351377033 then showed the 6-cell OTP form but the script timed out because the form has no EditText node: fixed here (script runs from main, so re-dispatch dev-app-login-capture role=pro after this PR merges; budget about 1 SMS). Still open: photo delete decision (BLOCKERS row 38), DEV_VERIFIED for any screen, device-only a11y/back checks.

Pro DEV evidence (2026-12-23): sign-in works on DEV and the four tabs were captured with real data, light and dark (run 51364256367, `design/verification/pro/DEV_CAPTURE.md`). No status raised: no reference comparison on device frames yet. Next for Pro: compare those frames with the references (findings 1-3 in DEV_CAPTURE.md), then extend the capture to job details/lifecycle (`--verify-pro-lifecycle`; needs a job for today on DEV and about 1 SMS per run, 5 per hour per phone). Workflow now wakes DEV services first (#874).

Pro batch D (2026-12-23): failed refresh now says so on every list screen incl. Jobs; neutral load-failed title; a11y labels (photos, rating stars, review criteria, schedule, profile sub-screens); DEV capture gains read-only job-details and reviews frames (unverified on device) and current job titles for the lifecycle run; profile header inset (#878). Open owner decision: profile band contrast (small lines and the status pill are below WCAG on the reference colours). Next: dispatch dev-app-login-capture role=pro once (about 1 SMS) and compare job details / reviews frames with the references.

Pro finishing pass (2026-12-24): second reference comparison of screens 21-26, 28-46, 49-70, 73-88 (headless renders; 45 passed, 17 not, see SCREEN_STATUS_MATRIX.md). No screen is DEV_VERIFIED. Open: DEV capture of these changes and reference comparison on device; the 17 not-passed screens mostly need API decisions; owner decisions: profile band contrast, photo delete, reschedule (screen 37).

## Control production programme — plan + screen 001
- Created `docs/production/control/` (master plan P0–P12 for 117 slots, status matrix, current screen, acceptance criteria, blockers, completed log). Statuses taken from `docs/control/CONTROL_AUDIT.csv` at b9164dc; none above PARTIALLY_IMPLEMENTED, no DEV evidence.
- Screen 001 (sign-in): header tagline + divider, two-line intro, card position/shadow; Keycloak-only fields kept as documented deviation. Two local capture rounds in `design/verification/control/signin-001-*.png`; analyze clean, 108 tests passed. Not run: DEV capture, CI. Next exact action: open PR, wait for CI, then 005 access denied and P1 (see CURRENT_SCREEN.md).

## Control navigation — Back policy
- `ControlShell._onBack` (PopScope): drawer → section's pushed screens (`maybePop`) → Home → exit only from Home (Android). Fixes app closing on nested screens. 4 new tests (`test/navigation_back_test.dart`), analyze clean, 112 passed. Map and open items (state/filters on section switch, deep links/push, post-login return, form dirty guard): `docs/production/control/NAVIGATION_MAP.md`. Next: fix section state keep-alive before B3.

## Business production plan (2026-12-21)

Plan and status live in `docs/production/business/` (master plan, status matrix, current screen, acceptance criteria, blockers). Screen 1 (order detail, README #18) improved on the local harness: analyze clean, `flutter test` 140 passed / 64 skipped. Not verified: CI, DEV capture, device. Next: PR green, then order 2 (refs 16, 17, 19, 23). Note: design matrix numbers differ from README for refs 18-30; join on file name.

## Business handoff (2026-12-22, main at `93b3791`)
Merged to main: sections A/B + navigation (#740, #748), C+D services/team (#755), D/E/F company + onboarding polish and compare evidence (#764, #768), section F round 2 compact onboarding header (#777), handoff (#782), section A re-compare + cancelled-order stepper (#783), confirm-sheet proportions and round 2 for refs 19/23-25 (#789), splash proportions ref 01 (#790), employee week time-grid ref 65 (#792), invite intro banner + SMS note ref 68 and ref 49/56 decision (#793). All required CI green on each merged head (one permitted re-run each for a DEV APK Gradle network error on #755 and an emulator-smoke 30-minute hang on #777; #793's first head failed `impact` on file-size gates and was fixed before merge). Local on the last code change: analyze clean, `flutter test` 148 passed / 67 env-gated skipped, architecture + complexity gates clean.
Compared with owner references (evidence + kept deviations in `design/verification/business/MATRIX.md`): refs 01-10, 19-27, 29-32, 33-56, 63-68. Status stays DESIGN_IN_PROGRESS everywhere: DEV capture via `dev-app-login-capture.yml` (role business) has NOT been run (cannot be dispatched from the agent sandbox).
Decisions: ref 56 tabs «Информация/График/Заказы/Действия» NOT built (first variant, ref 49 single scrolling profile, wins; actions exist as buttons); ref 65 week grid built from real bookings; ref 68 keeps the add/invite form with banner + SMS note (no catalog/employment-type API).
Open: ref 28 blocked (section G); remaining sections G+ per `docs/production/business/SCREEN_MASTER_PLAN.md`; ref 24/25 missing blocks need API data (work stages, photo report, estimate editing); backend backlog B-C1..B-C4 in `docs/production/business/BLOCKERS.md` (service analytics, delete/archive service, service type/visit fee/add-ons, moderation state/counts) as separate small PRs.
Next exact action: dispatch the DEV login capture for role business against the latest APK run on main, attach results to MATRIX.md; then start backend backlog B-C1 as its own small PR.
Backend backlog not started (checked 2026-12-22): `gradle compileJava` in `services/home-services` fails in this sandbox (cause not diagnosed; Maven 429s were the known reason earlier), so JVM/DB changes cannot be verified locally and must rely on CI. `GET /partner/services/{id}/stats` (order counters) and `POST .../deactivate|activate` (soft remove) already exist; B-C1 views are deliberately not tracked (never invent them), and B-C2 delete-vs-archive needs a product decision on bookings retention. Treat these as separate small PRs with CI as the only verifier.

## Control B1 merged + DEV login verified
- #741 merged (d15ccc5). DEV capture control run 50973836452 success after capture-script fixes #745-#747 (shared +7 field). Real DEV data seen. Open: Dashboard compact chips row clipped (see docs/production/control/CURRENT_SCREEN.md), navigation items (NAVIGATION_MAP.md), B2 backend (dashboard turnover/top cities, events feed). Not run: Back on a device, iOS.

## Refactoring checkpoint at f1fc5b7

One production source above 1000 lines remains in Control finance (#724). Checkout persistence is under review (#725). Recheck both against main before release. See [metrics](docs/engineering/REFACTORING_PROGRESS.md) and [prior handoff including Client, Control Web and ADR 015](docs/history/NEXT_TASK_ARCHIVE_2026-12-21.md).

## Client programme handoff (2026-12-21, after PR #743 merge `4af5699`)

Autonomous mode (no per-screen confirmation); delivery in batches of 5-10 screens per PR (see `docs/production/client/SCREEN_MASTER_PLAN.md`). Done: screens 1-4 (Splash, Welcome, Phone, SMS) VISUAL_VERIFIED on headless renders (not DEV/device); screen 5 Registration BLOCKED (legal texts). Central Back navigation fixed (`HomeShell`, `SignInScreen.onBack`) with `test/navigation_test.dart`; rules in `docs/production/client/NAVIGATION_MAP.md` (navigation is a completion criterion for every screen). Client suite 324 passed / 24 skipped. DEV capture of batch A not yet run (dispatch `dev-app-login-capture.yml` with the APK run id of main). **Batch B (6-11) merged via PR #744 and VISUAL_VERIFIED (headless); catalog goldens regenerated for the reference-sized chips.** **Batch C (12-16) merged via PR #754 (headless VISUAL_VERIFIED).** **Batch D (17-26) done on branch, PR pending:** 17-25 VISUAL_VERIFIED, 26 Dispute details UI_IMPLEMENTED (ref transcript-list rebuild open). **Next action (superseded):** Batch D merged (#767); Batch E on branch; was: Batch E (screens 27-43: notifications, profile, edit profile, addresses, payment methods, settings, language/theme, security, support, logout) in order, one commit per screen; then rebuild screen 26 transcript.

## Client screen-by-screen programme (2026-12-21) - screen 1 Splash

Owner brief: finish ZANGAR Client one screen at a time, stop for owner confirmation after each. Plan and status live in `docs/production/client/` (master plan = 46 screens, status matrix, current screen, acceptance criteria, blockers). Screen 1 Splash: backdrop/wordmark/loading dots rebuilt to reference 24 (`ZangarSplashBackdrop`, additive in zangar_design), `splash_test.dart` added, evidence in `design/verification/client/screen-01-splash/`. Local: Flutter 3.50.1 installed from the official archive; Client analyze clean, 315 passed / 24 skipped; zangar_design analyze clean, 62 passed. Headless render only; no device/DEV capture, so VISUAL_VERIFIED, not DEV_VERIFIED. PR #739 merged (d9ddbc9). Process amended: batch PRs of 5-10 screens (see SCREEN_MASTER_PLAN delivery process), no APK per screen. Per the owner's amendment (2026-12-21) continue automatically to screen 2 (Welcome) without waiting for confirmation; record external blockers and continue with independent screens.

## Open owner actions (as of 2026-12-20)

1. Import `.github/rulesets/main.json` so `main` is really protected and `ci-gate` is enforced (this sandbox cannot write rulesets: 403).
2. Decide on a Maven dependency mirror/cache: Maven Central answers 429 to GitHub runners for hours; retries only soften it. Home Services, Pro app and image builds on `main` were red from this on 2026-12-20. Adds a source of build dependencies, so owner-gated.
3. Java 25 (#605/#608): PRs change Docker stages to JDK 25 while `build.gradle` requires toolchain 21. Platform decision; `.github/dependabot.yml` now ignores Java majors.
4. Bucket lifecycle rule for unconfirmed/oversize uploads (Terraform) and set `ZANGAR_ENV=dev` on DEV Render before making Home Services/Beauty prod guards fail-safe.
5. Verify on DEV after deploy: one real FCM push (`firebase-admin` 9.12.0; `ZipException` root cause still unknown), one real photo upload per app (presigned PUT with signed `content-length`), Identity per-IP rate limit behind the Render edge (`X-Forwarded-For`).
6. Gradle dependency verification (`verification-metadata.xml`) needs a real dependency resolution; blocked here by the same Maven 429. Needs a CI job or an unthrottled network.

## R4 — Beauty appointment scope

Moved single-appointment reads to AppointmentReadRepository. Only three factories can construct AppointmentScope for consumer, partner and specialist. Updates still use the same bound predicates and transactional entry points. Added negative read and cancel assertions for a second consumer and verified the expected pending state in the owner assertion. AppointmentService 434 → 400 lines. Estimated cyclomatic sum 78 → 81, weighted score unchanged at 38. Integration validation pending CI.

## R4 — Beauty appointment reads

Moved consumer, partner, Pro and Control appointment lists, Control detail and idempotency lookup to AppointmentReadRepository (83 lines). AppointmentService 478 to 434 lines. CC estimate 72 to 78, weighted branches unchanged at 38. SQL literals and transaction annotations preserved. Added AppointmentApiTest assertions for owners and unrelated consumers and partners. JVM checks require CI because local Gradle distribution downloads fail.

## R3 — Refund and provider callbacks

PaymentsService 466 → 232 lines on 977be8f. PaymentWebhookService and PaymentRefundService
own separate transactional entry points. PaymentIntentRepository shares intent reads,
owner locking and events. FinanceController owns reports, settlement reads and commission rules. IntentView keeps its wire fields. Added consumer and business
refund denial assertions plus a zero-refunded balance check. SQL and annotations
compared by syntax tree. Gradle distribution refused locally. Require Home Services CI.

## Sign-in screens — shared phone field (Client, Business, Pro, Control)
- New shared `ZangarPhoneField` / `PhoneFieldController` in `packages/zangar_phone_signin`: KZ preselected, +7 shown, flag + chevron country picker (KZ/RU/KG/UZ), grouped national number, numeric keyboard, paste of +7/8/7 forms, caret-safe editing, E.164 output; continue button enabled only for a complete number. Business, Client, Pro and Control (DEV phone form) use it with per-app styling. Pro got the reference Z/roof mark and the bottom RU/KK/EN row; Client switcher is now the Business-style globe pill. OTP stays 6 digits; Keycloak flow untouched.
- Evidence (before/after, local headless captures, not device): `design/verification/{client,business,pro,control}/signin-shared-phone-*.png`. Kept deviations: disabled (empty-field) button state differs from the always-enabled reference button; app logos for Client/Business/Control are the existing brand assets (reference images differ slightly); Control reference is an e-mail/password mock, the production path stays the browser flow (ADR-009), the phone form shows on DEV only. Local: analyze clean and all tests pass in the package and all four apps. No status raised in matrices.

## Native Mobile Experience — task #4 clipboard helper
- `ZClipboard.copy` added to `zangar_design`; Pro job address now uses it. No new dependency. Local: analyze clean (zangar_design, zangar_pro, zangar_client), zangar_design 62 and zangar_pro 59 tests passed (26 skipped). Not done on purpose: new copy buttons (order number, promo, link) on owner-reference screens — each needs the design conformance loop; Control CSV export left as is. Not run: Android build, device check. Next: task #5 ExternalLauncher.

## R8 — Job details

Job screen 954 to 475 lines. Five standalone components for cancellation, route preview, estimate, final report and actions. CC 103 to 107, weighted 128 to 104. Analyzer clean. 59 tests passed before #733 and 61 after integration, 26 skipped. Compared 120 screenshots twice and again after integrating #733. Only eight clock displays changed per round.

## R8 — Pro job list

jobs_screen.dart 990 to 431 lines. Shared status rules for segment counts and filtering. Separate list, sorting and filter screen. CC 108 to 103, weighted 112 to 105, repeated windows 8 to 4. Analyzer clean, 61 passed and 26 skipped including two new passing filter tests.

## R8 — Pro chrome

Split pro_chrome.dart (1090 lines) into a seven-line export surface and seven focused modules (max 314). Analyzer clean, 59 tests passed, 26 skipped.

## R8 — Pro schedule
- schedule_screen 1126 → 356, split into schedule_day_view / schedule_month_view / schedule_company_card / schedule_widgets; captures byte-identical (except the 8 known non-deterministic job-screen ones). Next: Pro pro_chrome (1090), jobs_screen (990), job_screen (954); Business order_screen (1247); Control overview_screen (1120), finance_screen (1010).

## Native Mobile Experience — task #3 haptics (Client)
- `ZHaptics` (selection/success/error) added to `zangar_design`, applied in Client checkout (validation error, order placed/failed) and favourite toggles (service details, search, home). No new dependency. Local: `flutter analyze` clean for zangar_design and zangar_client; zangar_design 58 tests and zangar_client 305 passed (24 skipped). Not run: Android build, device/iOS check. Next: Business, Pro, Control call sites; then task #4 clipboard.

## R7 — Dispute detail panels

Separated dispute facts, header and resolution, tabs, messages, photo display and composer. The screen retains sending, upload state, authorization-aware requests and signed URL caching. Focus after a tab change now checks that the screen is still mounted on the thread. Screen 826 → 463 lines. Estimated cyclomatic sum 104 → 110 and weighted score 87 → 94. One repeated ten-line window is widget delimiters and build setup. Analyzer and three dispute tests passed. The detail capture matched byte for byte. No golden updates.

## R7 — Company onboarding

Onboarding flow 1234 → 489 lines. Extracted step selection, localized options, shared logo, field rendering, application details and status panels. Submission, lifecycle and controller disposal stay in the flow. Analyzer clean, 16 onboarding tests passed, regular suite 134 passed with 64 skips.

## R8 — Pro dashboard
- dashboard_screen 1238 → 377, split into dashboard_cards / dashboard_notices / dashboard_summary / dashboard_states; captures byte-identical (except the 8 known non-deterministic job-screen ones). Next: Pro schedule_screen (1126), pro_chrome (1090), jobs_screen (990); Business order_screen (1247); Control overview_screen (1120), finance_screen (1010).

## Native Mobile Experience — Stage 0 audit and plan (docs only)
- Added docs/mobile/ZANGAR_NATIVE_MOBILE_EXPERIENCE_PLAN.md and NATIVE_CAPABILITIES_MATRIX.md (static audit of main aa2c285; no device/CI evidence, so no status above PARTIALLY_IMPLEMENTED). No code, dependencies or architecture changed.
- Findings: no `ios/` project in any app; release builds signed with the debug key; no crash reporting; accessibility device checks never done. Correction: the earlier "unused Pro location permissions" finding (S3) was wrong — Pro uses device GPS for the job route via `kunde_maps_sdk`; permissions stay.
- Next exact action after owner agrees the plan: task #1 is now only a verification of the SDK's location-permission flow; then task #2 (release signing; needs owner keystore). Owner decisions needed: Apple account/iOS start, keystore, links domain, crash-reporting provider.

## R8 — Pro profile
- profile_screen 1529 → 309, pages split into profile_* modules; profile captures byte-identical. Pro captures pro24/29/31/33 are non-deterministic between runs (time-dependent) and should be fixed before they are used as evidence. Next: Pro dashboard_screen (1238), schedule_screen (1126), pro_chrome (1090), jobs_screen (990); Business order_screen (1247); Control overview_screen (1120), finance_screen (1010).

## R6 — Client support screens

Extracted creation, appeals, FAQ, attachment picker and shared presentation from the Client support hub. Preserved all public screen imports. Hub 847 → 163 lines. Largest extracted file 293. Estimated cyclomatic sum 61 → 64, weighted 37 → 38. Preserved the unsaved form guard from b1daca2 and added a cancel and discard regression. Before the refresh, 34 focused tests passed. Nine P7 screenshots matched byte for byte. The first opt-in suite exposed two broken captures on main. With the independent test fix in #765, all 16 light and dark captures match before and after. No golden updates.
## R6 — Client account security

HttpSecurityApi reuses BookingTransport for five authenticated operations and keeps the HttpBackend facade. Added 401 and 403 propagation tests for all five operations. No authentication or retry policy changes. HttpBackend 829 → 819 lines. Estimated cyclomatic sum 131 → 138 including forwarding methods, weighted score unchanged at 40. Flutter analyzer and all ten security tests passed locally.

## R6 — Client support and notifications

Extracted HttpSupportApi and HttpNotificationsApi behind the existing HttpBackend facade. Both reuse BookingTransport and the same wall time parser as slot and order responses. HttpBackend 878 → 829 lines. Estimated cyclomatic sum 138 → 142 including forwarding methods, weighted score unchanged at 46. Analyzer clean and nine focused tests passed, including two new wall time regressions. No widget or golden changes.

## R10 — Client order localization

Split order copy into list, payment, history, changes, estimate and review resources. The existing const map remains the public entry point. Largest file 826 → 221 lines. Dart JSON equality verified the exact content and order of 270 entries per locale across ru, kk and en. Two new tests guard keys and parameter names. The initial 57 order tests, including goldens, passed before synchronizing with b1daca2. Recheck in CI.

## R6 — Client payment transport

Payment requests now use HttpPaymentsApi over the existing authenticated BookingTransport. HttpBackend 915 to 878 lines, CC 141 to 149 including compatibility methods, weighted 50 unchanged. Added five tests covering denied access, missing payments and retry keys. Analyzer clean, 11 payment tests passed, full Client 310 passed and 24 skipped.

## R9 — Analytics data loading

AnalyticsSample now loads the required orders and optional datasets in the existing order. The screen replaces the sample on success and clears it on 401/403. Three new widget tests cover 401, 403 and 503 refresh responses. Analyzer and four analytics tests passed. All six opt-in analytics screenshots matched byte for byte. AnalyticsScreen 837 → 769 lines. Estimated cyclomatic sum 88 → 86 and weighted score 84 → 75.

## R9 — Finance presentation

Split finance_screen.dart from 1010 to 328 lines. Payment and payout lists share table cells. Separate settlement details, accrual and CSV dialogs. CC 116 to 115, weighted branches 101 unchanged. Analyzer clean, 108 passed, 66 skipped. All nine finance-related captures matched twice.

## R9 — Support queue

support_queue_screen.dart 940 to 260 lines. Separate adaptive request list and reply screen, preserving existing exports. CC 87 to 88, weighted 79 to 77. Analyzer clean, 108 tests passed and 66 skipped. Queue and reply captures identical twice.

## R9 — Control overview

Overview screen 1120 → 265 lines. OverviewData groups requests per refresh. KPI, latest orders, queue, charts and painters have independent modules. Added HTTP 401 and 403 tests for restricted fallback reads. Local analyzer clean, 11 focused tests passed, 108 regular tests passed and 66 skipped.

## R9 — Control orders
- OrdersScreen 1559 → 204 and order details split into tab widgets; captures byte-identical. Next in Control: overview_screen (1120), finance_screen (1010). Other large files: Pro profile_screen (1529) and dashboard_screen (1238), Business order_screen (1247).

## R7 — Employee activity

Employee activity 951 to 491 lines. Shared specialist initials, schedule and duration formatting. Group orders once per successful load and calculate merged intervals once per selected day. CC 185 to 166, weighted 216 to 184. Added four tests. Analyzer clean, 140 passed, 64 skipped. Month and week snapshots matched twice.

## R7 — Employee details

Employee screen 1141 → 468 lines. Split order history, employment toggle and read-only cards. Unified specialist initials and localized working hours. Two new tests cover Cyrillic and supplementary code points, mixed hours, weekday ranges and gaps. Analyzer clean, 136 passed and 64 skipped.

## R2 — Control review moderation

ServiceCatalogController 421 to 294 lines. ControlReviewController (151) owns moderation, including the locked publication update and audit insert. CC 76 to 77, weighted 106 unchanged. Compared annotation, method name and literal multisets. Only the additional controller annotation differs. Added consumer denial checks for detail and publication. JVM checks require CI.

## R2 — Offer catalog

Moved public, partner and Control catalog handlers to OfferCatalogController, OfferCatalogService and OfferCatalogRepository. OfferHours resolves defaults once per write and checks that at least one slot fits. Booking-time offer snapshots stay in BookingRepository. BookingService 504 → 439 lines, BookingRepository 507 → 376, BookingControllers 322 → 258. Estimated cyclomatic sum 328 → 324 and weighted score 208 → 199. Two new tests cover defaults and the one-slot boundary. Existing edit, tenant, permission and schedule lock tests run in CI.

## R2 — Control queries
- ControlQueries split out of BookingRepository (979 → 773). Verify Home Services CI. Next: offer catalog and problem-photo/draft SQL still in BookingRepository, then BookingService (659), Pro JobScreen (954), Control OrdersScreen (1559).

> Short handoff file. Sections older than 2026-12-19 (hardening part 1/2, FCM, CI review parts 1-3, Control/Client/Pro visual programmes, Beauty media) are archived verbatim in `docs/history/NEXT_TASK_ARCHIVE_2026-12-19.md`. Add new sections at the top; move old ones to the archive when this file passes ~150 lines.

## R11 — Pro test fixtures
- The standard suite and all 24 optional capture scenarios passed locally after extracting shared fixtures.

## R8 — Pro actions and completion

JobScreen 4346 → 954 lines. Isolated customer, action, decline, completion and report routes, status, progress, photos and detail cards. Analyzer clean, 59 passed, 26 skipped. Two opt-in capture runs passed all 24 scenarios. Next review the remaining state and action handlers. Track missed history tap separately.

## R8 — Pro job routes
- Extracted problem and reschedule routes. Two fixture comparison rounds recorded in design/verification/pro/MATRIX.md. Remaining JobScreen work is open.

## R2 — Booking membership

Reuse PartnerAccess.membership for five lookups across booking access, lifecycle and masked calls. Removed one SQL copy and five repeated 403 mappings. Role decisions and assigned-only predicates remain at their original call sites. Estimated cyclomatic sum 263 → 263 and weighted score 195 → 195. Tenant and role regressions require Home Services CI.

## R2 — Mediated call sessions

Separated masked call requests for partners and Pro from Booking. BookingService 613 to 578 lines, BookingRepository 566 to 541 and BookingControllers 345 to 334. CC 314 to 317, weighted 191 unchanged. Verified existing SQL, annotations, expiry and session reuse. PartnerMembersApiTest, PartnerContractsApiTest and ProWorkspaceApiTest retain assignment, role and tenant restrictions. JVM checks in CI.

## R2 — Support photo access

Split support photo storage and owner checks from SupportService (436 to 310 lines). Reused post-commit cleanup and shared the uploaded-photo query after distinct access checks. Weighted branches 209 unchanged, CC 303 to 307 across touched production files. Added foreign confirmation and Control photo denial assertions. Architecture checks passed. Gradle download refused locally, JVM tests require CI.

## R2 — Booking audit events

BookingEventRepository owns timeline reads, cancellation attribution and lifecycle event inserts. Shared consumer ownership lookup and post-commit cleanup for checkout, dispute and review uploads. BookingRepository 596 to 566, BookingService 619 to 613. CC 506 unchanged, weighted 354 to 350, repeated windows 6 to 0. Added synchronization callback tests for rollback, commit and no transaction. SQL literals unchanged. Require JVM and PostgreSQL CI.

## R2 — Checkout persistence

Moved owner-scoped drafts and problem photo SQL to CheckoutRepository. BookingRepository 773 to 685 lines. Weighted branches 256 unchanged, CC 353 to 356 including extracted replay validation. Compared SQL literals and annotations. Service transactions, advisory locking and idempotent attachment stay intact. CheckoutApiTest covers cross-owner and cross-tenant denial. Local Gradle download refused, require Home Services CI.

## R2 — Partner profile

Moved company profile reads and writes to PartnerProfileController, PartnerProfileService and PartnerProfileRepository. Retained the owner permission check, transactional write and tenant predicate. Added denied writes for viewer, staff and manager. BookingControllers 334 → 322 lines, BookingService 578 → 562 and BookingRepository 541 → 507. Estimated cyclomatic sum 304 → 308, nesting-weighted score unchanged at 187. Integration checks pending CI.

## R2 — Partner statistics

Separated partner reporting HTTP, access checks and SQL. BookingRepository 685 to 596 lines, BookingService 648 to 619 and BookingControllers 364 to 345. CC 346 to 349, weighted 222 unchanged. Verified SQL, route and annotation parity including repeatable-read and BOOKINGS_READ_ALL. Retained PartnerContractsApiTest and PartnerMembersApiTest denial coverage. JVM verification in CI.

## R2 — Booking availability

BookingSlotService owns slot enumeration and the shared creation and rescheduling checks. Rescheduling still excludes the current booking. No change to authorization, transaction entry points or SQL. BookingService 578 → 520 lines, estimated cyclomatic sum 151 → 150, weighted score 155 → 149. Booking, lifecycle and team schedule coverage runs in CI.

## R2 — Specialists and schedules

Verify Home Services CI for schedule ownership, invite acceptance, assignment and Control. Remaining catalog, events and partner data still live in BookingRepository.

## R2 — Dispute extraction
- Further extraction of estimate and photo workflows keeps the shared booking lock in BookingRepository. See the progress log for metrics.
- BookingAccess centralizes caller checks. Verify Home Services CI for dispute, tenant, contract and PostgreSQL scenarios. Remaining work in docs/engineering/REFACTORING_PROGRESS.md.

## R7–R10 — Localized resources
- All 5397 dictionary values preserved. App test counts and separate Business status-key issue are in docs/engineering/REFACTORING_PROGRESS.md.

## R3 — Settlement boundaries
- PaymentsService 729 → 466 lines. Ledger postings and transfer receipts use the caller transaction. Read-only reports moved to SettlementQueries. PR #681 merged as 64be1eb.

## R10 — Shared checkout widgets
- Component modules retain the checkout import path. Client checkout goldens and two rounds of P4 captures matched.

## R1 — Versioned migration history

Protect all 66 versioned SQL migrations in deployed service source trees against edits, deletions and renames relative to the base. New versions remain allowed. Repeatable SQL, test resources and templates are excluded from this immutability check. No SQL changed. Architecture tests 69 to 71, all passed locally.

## R1 — Iterative cycle detection

Replaced a recursive search per edge with iterative strongly connected components in O(V + E). The previous gate hit RecursionError on a synthetic chain of 1500 imports. Two new tests cover depth and one-way bridges between cycles. All 73 Python tests passed. Exact parity with the previous gate on 4096 directed four-node graphs, R0 (139 findings including 59 cycle edges) and b1daca2 (44 size findings and zero cycle or boundary findings). At b1daca2 the inventory covered 3000 files including 360 Java and 660 Dart. Production maxima were 439 and 847 lines respectively. No Java or Dart parser errors.

## R1 — Complexity and boundary checks

R0 parser thresholds and rollout are in docs/engineering/REFACTORING_PLAN.md. Added conditional Dart directives, part files, Identity and template boundary checks. Registry passed, 69 Python tests green. Manual scan on 13e8f9a produced 110 advisory observations with zero parser failures.

## R1 — Architecture Gate
- Local baseline 80 size flags and 59 cyclic edges. See docs/engineering/REFACTORING_PROGRESS.md. Next isolate Booking SQL under existing authorizations.

## R7 — Order navigation

Unified pending and detail routing using Order.canDecide. The incoming order receives its notifications builder. Explicit cyclic import edges 2 → 0 on 977be8f. Analyzer clean, 134 tests passed, 64 skipped. The pending-order test visits notifications and returns to the same order before acceptance.

## R7 — Service wizard

Separated all five steps, preserving parent ownership of validation, controllers, publish and uploads. 1114 to 362 lines, aggregate CC 119 and weighted branches 129 unchanged. Analyzer clean, 134 passed, 64 skipped.

## R7 — Service catalog and team

Service list 1336 → 351 lines. Team list 747 → 454. Separated editing, publication, visibility confirmation, offer and identity cards. Business cyclic import edges 10 → 2. Remaining cycle links notifications and incoming orders. Analyzer clean, 134 passed, 64 skipped. See Business matrix.

## R7 — Business order details

Extracted the order header, summary, specialist, cancellation, inline photos, confirmation and surface. Screen 1247 → 448 lines. Existing map injection and action exports retained. Analyzer clean, 134 tests passed and 64 skipped. Specialist card nesting flagged for review at depth four.

## R7 Business order presentation

Shared price, order and dispute presentation removes 30 of 40 Business cyclic import edges. Analyzer clean, 134 tests passed, 64 skipped. Team and navigation cycles remain.

## R4 — Beauty appointment boundaries
- AppointmentService 647 → 478 lines. Verify review moderation, specialist time off and tenant isolation in Beauty CI.

## R0 — Architecture inventory
- Baseline 188596a measured. See docs/engineering/REFACTORING_PROGRESS.md for gaps and next checks.

## R11 — Client capture navigation

Reproduced two broken opt-in Client screenshot flows on d8141f4. Reused openPhoneSignIn from the guest profile and the checkout-back address key. Added a support destination assertion. Both themes now pass (16 PNGs). Analyzer clean. Test file 100 → 103 lines. On b1daca2 the P9 test now explicitly discards the unsent rating. Verified both review and estimate screenshots locally. No production or golden baseline changes.

## R11 — Business workflow tests

Split the 830-line Business scenario suite into workspace (192), order history (236), disputes (173) and team operations (324). All 24 test titles preserved and all 24 passed in isolation. Full Business suite 147 passed, 65 skipped. Analyzer clean. No design-capture or production files changed.

## R11 — Business design captures

The 914-line capture suite now has a 13-line entry point, five scenario modules and shared fixtures. Largest module 493 lines. Kept all 50 test declarations and both parameterized loops. The original capture command still works. Five captures matched byte for byte on b1daca2 including updated order detail and notification fixtures from #748. Analyzer clean. The workflow now watches extracted modules and runs the previously omitted orders suite in a separate output directory. All three order captures rendered locally. No production changes.

## R11 — Business UI fixtures

Replaced the 938-line ui_test.dart with workspace, order details and queue suites (191, 150 and 262 lines). Shared order and service fixtures no longer require imports from test entry points. All 34 distinct test titles in the two source suites preserved. Business analyzer clean, 136 passed and 64 skipped.

## R11 — Checkout capture steps

Shared slot selection and address entry with the functional checkout suite. Both optional checkout journeys now verify placement and tracking at 320 and 360 dp. Preserved 14 capture names. checkout_test.dart 456 → 433 lines, screenshots_test.dart 80 → 93, shared steps 29. Local analyzer clean and 24 checkout, screenshot and golden tests passed. No production changes.

## R11 — Pro empty history

Repaired the off-screen hit in fixture 83. Assert tab hit-testing and localized empty titles. Two runs of 16 captures matched, only 83 changed from baseline. Analyzer clean, 59 passed, 26 skipped in the regular suite.

## R9 Control estimate tab

Extracted the estimate tab and shared display functions. Orders screen shrank from 1958 to 1559 lines. Removed both Control cycle edges. Analyzer clean, 102 tests passed, 66 skipped. Order detail still needs decomposition.

### Handoff 2026-12-22 (Batch E)
Batch D merged as #767 (371bf53). Batch E (27–42, 45, 46) VISUAL_VERIFIED on branch, PR pending/merged per git log. Remaining Client work: screen 26 transcript rebuild, screen 43 post-logout screen, navigation open items (unsaved-changes guards on forms, iOS swipe-back, scroll/filter preservation, duplicate-push guards), screen 5 + 44 BLOCKED, DEV capture via dev-app-login-capture.yml after merges, final docs/report.

## Client DEV verification (2026-12-22)
Merged #771 (navigation guards), #772/#773 (capture script fixes: violet-gradient OTP CTA, «Найдено» header). DEV capture run 51000752763 (APK run 50993998426, main 3473cf1) PASSED for search x3, favorites screen (empty), security hub, dispute thread; evidence in `design/verification/client/dev-2026-12-22/`. Failed/not verified: `--verify-favorites` (51001535496), `--verify-details` (51001496750; one run was also cancelled by the workflow concurrency group: never dispatch captures in parallel). Reason: the scripts still target Home popular-services hearts removed in Batch B. Exact next action: rework those two script paths onto catalog/search hearts (add `Semantics(checked:)` to the hearts), then re-run one flag per workflow run, spaced out (Keycloak 5 SMS/phone/hour; ~8 logins used 07:00-07:45 UTC, wait before the next).

Update: catalog/search favourite hearts now expose checked state (`Semantics(checked:)`, test `favorite_semantics_test.dart`); `--verify-favorites`/`--verify-details` reworked onto the Services catalog (Home has no service hearts). Not yet re-run on DEV (SMS rate limit: wait, then one flag per run).

DEV captures status (2026-12-22 09:20 UTC): only `--verify-new-screens` passed. `--verify-favorites` failed 6 times on the notification prompt after relaunch; script now pre-grants POST_NOTIFICATIONS (untested). Five logins were used 08:38-09:16 UTC: wait at least until 10:20 UTC (Keycloak 5 SMS/phone/hour), then dispatch favorites once (APK run 51007859668), then details once; if either fails, read the diagnostic artifact and stop after one more attempt.

## Control production track — handoff 2026-12-22 (session after B2)
- Merged to main: #741, #745–#747, #750 (B1), #776/#780 (006 dashboard insights API + cards), #784/#788 (007 events API + screen), #791 (B11 admins blocker, disputes tab short label, DEV capture `--verify-control`).
- DEV: Home Services migrate + deploy of f0efb0f done (runs 51024812705, 51025324790). Control capture (APK run 51024578057, capture run 51026508471) shows Home with the Event center entry on the real device.
- **Exact next action:** a successful main APK run for 92f8827 is needed (Control app run 51031044714: `Emulator smoke` failed twice on adb "Unable to connect to adb daemon", i.e. infrastructure; the one allowed re-run is used). The next push to `apps/zangar_control` on main starts a fresh run; then dispatch `dev-app-login-capture.yml` with `role=control`, `verify_control=true`, `apk_run_id=<that run>` to get dashboard insights / event center / orders captures, compare them with ref-060/ref-148/ref-164 and only then raise 006/007/036 statuses.
- Blocked, owner decision needed (docs/production/control/BLOCKERS.md): B11 (Administrators 102–108), B12 (Clients 010–014), B3 role model, B4 Keycloak web client. Independent sections continue: Specialists, Reviews, Finance, Disputes/support, Catalog, Geography, Analytics, Settings.
DEV captures update (2026-12-22 10:30 UTC): `--verify-favorites` (run 51032529824) and `--verify-details` (run 51033869157) PASSED after the pre-grant fix; evidence in `design/verification/client/dev-2026-12-22/`. DEV-verified so far: search x3, favorites screen + toggle persistence, security hub, dispute thread, service details. Not yet DEV-verified: catalog (`--verify-catalog`), orders/review (`--verify_orders`, needs fixtures), checkout, city picker. Keycloak limit: 2 logins used since 10:22 UTC; spread the rest, one flag per run.

Section F merged in #803 (f79e5dc). Sections G+H on the branch: 46 DESIGN_LOCAL_VERIFIED (drop zone, tonal actions); 47/48 NOT_APPLICABLE (OS pickers); 49-52 AUDITED with GAP majors (thumbnail strip, upload queue screen, error modal, thumbnail grid); 53-55 AUDITED, structure matches. Next action: PR for G+H on green CI, then section I (schedule 56-60).
DEV catalog capture PASSED (run 51048983997, 2026-12-22 11:50 UTC); evidence in `design/verification/client/dev-2026-12-22/`. Open minor finding: keyboard reopens on Back from service details when the catalog search field was left focused (fix needs unfocus before pushing details; catalog_tab.dart is size-capped, extract first). Remaining DEV captures: orders/review (`--verify-orders`, fixtures), checkout, city. Logins used in the last hour: 11:10, 11:23, 11:35, 11:47 UTC; wait until after 12:10 UTC for another.

Keyboard-on-return finding FIXED in code (picking a category unfocuses the catalog search field; `test/catalog_test.dart` pins it, fails without the change); needs a DEV re-check with the next catalog capture run.

Sections G+H merged in #806 (e447423). Section I (schedule 56-60) audited in round 1, no code change: structure matches for 56-58 (nav order and brand header kept, no breaks in API, day-badge truncation at 369dp to fix); 59 and 60 are GAP major (dedicated screen / only the availability toggle is backed by the API). Next action: section J (reviews/disputes 61-65).

Section J (61-65) audited in round 1, no code change: structure matches; deviations are by rule (client identity hidden) or missing API (reply, materials, participants). 63 not reviewed. Next action: section K (profile/settings 66-75).

Section K (66-75) audited in round 1, no code change. 71/72 language and theme rebuilt as full screens with Подтвердить (DESIGN_LOCAL_VERIFIED); 73-75 security/passkey/devices lack controls the reference shows because Identity owns them (no API; no password/2FA by rule). 67-69 compare images stored but not inspected; 70 not reviewed. Next action: section L (support/sign-out 76-80), then M (81-88); then second rounds, starting with the 71/72 full-screen rebuild.

Section K merged in #808 (a45b695). Section L (76-80) audited; real fix: the support/dispute thread composer no longer says 'Отправить клиенту' (Pro must not contact clients) and uses an input + send icon. 77 GAP (no subject/attachments in the API). Next action: section M (81-88 system states), then second rounds for AUDITED screens.

Section M (81-88) audited in round 1, no code change: composition matches, illustrations are simplified glyphs. All 88 screens have now been through at least a round-1 audit. Remaining work, in order: second compare rounds to raise AUDITED screens (priority GAP majors: 49-52 photos, 59/60 schedule, 77, 79 bubbles; 82-85 not individually inspected; 63, 67-70 not reviewed; 42 not reviewed); backend PR for screen 37; DEV verification only after an APK run on main (release gates).
Keyboard-on-return fix VERIFIED on DEV (catalog run 51057625183, APK 51054726059 = main 1e426a1, 12:35 UTC); evidence `design/verification/client/dev-2026-12-22/*-after-fix.png`. Latest Client APK for DEV captures: run 51054726059. Logins in the last hour: 12:30 UTC (11:47 aged out). Remaining DEV captures: orders/review (fixtures), checkout, city.

DEV orders capture PARTIAL (run 51059785107): Orders tabs render real DEV data; review flow blocked by stale fixtures (see BLOCKERS 'DEV orders/review capture'). Not retried: do not loop the fixtures workflow. Remaining DEV captures: checkout, city. Logins in the last hour: 12:30, 12:43 UTC.

DEV checkout capture PARTIAL (run 51062239959): flow verified up to the confirmation step; script CTA label fixed (Отправить заказ). Re-run checkout once after merge, no earlier than ~13:31 UTC (logins used: 12:30, 12:43, 12:50, 12:55). Remaining after that: city capture.

Round 2 on 59/60 (no code change): remaining gaps are API-bound (breaks, intervals, exceptions, notice period); recorded in each COMPARISON.md. Next: review never-inspected screens 42, 63, 67-70, 82-85, then screen 37 backend.

Inspected 63 and 67-70 (round 1b): all gaps are API/ownership-bound and recorded per screen. 42 and 82-85 inspected as well; every screen now has a recorded inspection.
DEV checkout re-run (51070365361): the app restored the previous checkout draft; script now keeps a restored draft (details+address). Next: one more checkout run after this merges, then the city capture. Logins in the last hour: 13:35 UTC only (12:55 aged out at 13:55 is NOT yet; counted: 12:55, 13:35) - spread by >= 15 min.

Screen 37 backend analysis recorded in BLOCKERS.md: needs Control/booking changes and a decision on who approves reschedules; not started. Remaining Pro work is Pro-owned: second rounds for AUDITED screens and DEV verification after an APK run on main.
DEV checkout capture attempts 3-4 (51074403397, 51077787589) failed from runner instability (emulator lost; service-details request error state with Retry). Script is already fixed on main (cc37f2e). Next: one more checkout run, then the city capture; SMS logins used 13:35, 13:54, 14:10 UTC - wait for the window (>=14:35 for the next pair).

DEV checkout attempt 5 (51145087085, 19:11 UTC): emulator lost again right after 'Notification permission declined' (3rd time in this pattern). Script now pre-grants POST_NOTIFICATIONS before first launch for every flow; re-run checkout after merge.

DEV checkout run 51147024398: order placed on DEV (Z-100068) with confirm + placed screens captured; tracking/restart not reached (emulator lost). Logins used 19:11, 19:22 UTC.

DEV city capture run 51148612510 timed out waiting for the current city in the Home header and left no diagnostics; capture_client_city now saves a failure screenshot + label dump. Re-run after merge (logins used 19:11, 19:22, 19:29 UTC).
## Business refs 24/25 — work stages, master comment, estimate revision (2026-12-22, branch `agent/refs2425`, not pushed)
- Backend (`services/home-services`): `V65__order_stages.sql` (tables `order_stage`, `order_work_note`; `estimate.revision/revised_at`). New API: `GET /pro/jobs/{id}/work-report`, `GET /booking-requests/{id}/work-report`, `GET /partner/booking-requests/{id}/work-report`; stage `POST`/`PATCH` and `PUT master-comment` under `/pro/jobs/{id}` and `/partner/booking-requests/{id}`; estimate revision `PUT /pro/jobs/{id}/estimates/{estimateId}` and `PUT /partner/booking-requests/{id}/estimates/{estimateId}`; consumer approve/reject accept optional `?revision=` (409 `estimate_revised`). OpenAPI + `ContractDriftTest` (342 operations). Tests: `WorkReportApiTest` (6) plus full suite 353 run, 0 failures, 7 skipped (local PostgreSQL 16). Runtime grants: `order_stage`, `order_work_note`, `DELETE` on `estimate_line` (added to `ops/runtime-grants.sql`; ops must re-run grants after migrate).
- Business app: work stages card, master comment card, «Изменить смету» + edit form (`lib/ui/work_stages_card.dart`, `master_comment_card.dart`, `estimate_edit_screen.dart`, `lib/orders/work_report.dart`); RU/KK/EN; evidence in `design/verification/business/MATRIX.md`.
- Follow-ups: Pro app UI to create stages/comment/revise (endpoints exist); Business role signal to hide write controls for VIEWER; photo upload from Business (no contract); DEV capture of refs 24/25 after merge.

2026-12-22 session handoff (Client chat): merged #819/#826 (capture fixes + checkout order-placed evidence). City capture 51152174401 failed because the shell opens on Profile after sign-in (script now taps Home first; re-run after merge). Open PR #834: screen 26 rebuilt to reference (headless) + 14 navigation tests, full local checks green. Five parallel subagents (a11y audit, i18n audit, states audit, visual second-round screens 2-12 and 27-43) were launched in worktrees under .claude/worktrees; two stopped on the weekly API limit (resets 2026-12-24 14:00 UTC) with no commits - resume them via SendMessage after the reset, or redo. Nothing in worktrees is pushed. DEV logins used: 19:11, 19:22, 19:29, 19:46 UTC.

2026-12-23 handoff (Client chat): merged #834 (screen 26 rebuild, navigation-state tests, i18n audit, screens 6-12 audit, city-capture Home-tab fix; d2c69f06) and #843 (round-2 audit of screens 27-43, 35cd95fa). City capture on main with the Home-tab fix (run 51163004677, 20:39 UTC) failed: the emulator vanished ~1 minute after the SMS challenge was submitted, before any screen label dump (same runner instability as checkout runs 51061451302/51074403397/51145087085). Not retried to stay within 5 SMS/hour per phone; logins used 19:46 and 20:39 UTC. Next: one city run and one checkout tracking/restart run, spaced >=15 min; then a11y and states audits (agents a54031d3f1709a772 / a089e3c7bbf9f28e5 died on the weekly API limit; it resets 2026-12-24 14:00 UTC).

2026-12-23 07:47 UTC: DEV city capture PASSED (run 51279421518): picker, selection and dark variant captured; evidence in dev-2026-12-22/. Remaining DEV checks: city persistence after restart, checkout tracking/restart, screen 26. Login used 07:51 UTC.

## Business handoff 2026-12-23
- PR #821 merged to main as 80d04b8 (service lifecycle V66, D6 complete via Business, work stages/estimate edit V65, services UI). Ops: re-run `ops/runtime-grants.sql` after migrating (new tables offer_addon, offer_view_daily, order_stage, order_work_note; estimate_line DELETE).
- DEV capture: login works; run 51285221922 captured the Orders list then the emulator died (see MATRIX). Next: one more dispatch of `dev-app-login-capture.yml` (role=business, apk_run_id 51279506356, verify_business) when the emulator is stable; compare against references.
- Not done: second-wave agent tasks (navigation audit, role gating tests, i18n/dark/responsive audit, reschedule reason ref 26, visual re-check) failed on an API rate limit and must be rerun; statuses remain DESIGN_IN_PROGRESS.

## Business handoff 2026-12-23 (second batch)
- Batch PR: RU/KK/EN + dark/320dp/200% audit and fixes; unsaved-changes guard on estimate edit and decline screens; ref 26 reschedule reason (V76 `booking_event.reason_code`); role gating in the app plus backend security matrix test; visual re-verification of 36 screens with three shared layout fixes (verdicts in design/verification/business/MATRIX.md). Statuses unchanged (DESIGN_IN_PROGRESS).
- Local: home-services full test suite and zangar_business tests/analyze pass, architecture and complexity gates pass.
- Blocker (DEV): `dev-app-login-capture.yml` verify_business failed twice at the same point (runs 51285221922, 51414180806): orders list captured, then the emulator disappears before order detail (`adb: device 'emulator-5554' not found`). Cause unknown; next step is to capture logcat/emulator log for that step or try a larger emulator RAM, not to re-dispatch unchanged.
- Open: services extras card, service status screen and finance screen are not yet gated by role in the app (server does enforce); major visual gaps listed in MATRIX (mostly missing backend data, ref 53 day timeline).

## Business handoff 2026-12-24
- #879 and #885 merged (reschedule reason V76, role gating, navigation guards, i18n fixes, visual re-check fixes).
- DEV capture: runs 51285221922, 51414180806, 51423411319 all lost the emulator right after the orders list, around opening an order with the native KUNDE map (cause not proven). The Business tour now runs the order detail last so the other screens are captured regardless. Next: dispatch once, compare the captured screens with references, then investigate the map on software GPU separately (KUNDE itself must not be modified).

## Client batch (2026-12-23/24): registration, account deletion, states, large text, a11y

Merged: #880 (`b09cc10f`) screens 5 and 44, payment error text and silent payment-method delete fixed, 29 data-state tests, large-text overflow fix on checkout confirmation; #889 (`a0033a93`) 48dp tap targets on shell and home plus guideline test. Screens 5 and 44 are headless-verified only; no DEV capture (the capture script has no flags for them).

Owner must replace before PROD: agreement and privacy DRAFT texts (`apps/zangar_client/lib/legal/strings_legal.dart`, KK needs review); decide retention and a real deletion endpoint (screen 44 only files a support request); consent is not recorded server-side.

Open: DEV checkout capture loses the emulator about 60s after "SMS challenge submitted" (run 51373731873 and earlier ones); needs logcat/emulator diagnostics in the shared `dev-app-login-capture.yml`. Unverified on DEV: checkout tracking and restart, city persistence after restart, screen 26. CI: Business emulator smoke once hung on `adb emu kill` until the job timeout (run 51423411479, passed on re-run).

## Business DEV capture status 2026-12-24 (stop re-dispatching unchanged)
- Verified on DEV: sign-in and the orders list, including the long-address fix (`design/verification/business/dev/dev_orders_list_run51517470021.png`).
- Not captured on DEV: company edit, disputes, services, team, order detail, dark theme. The emulator process dies a few minutes after sign-in; business, pro and client runs all show it.
- Ruled out: host memory (10 GB free, no OOM line), 4 GB guest RAM did not help, disabling emulator Vulkan did not help (both reverted). The host kernel log step stays in the workflow.
- Untried: another system image or API level, a different `-gpu` mode, splitting the tour into shorter runs, a physical device. Company edit also never showed its Save button before the crash; not reproduced locally.

## Client DEV check (2026-12-24)

DEV evidence in `design/verification/client/dev-2026-12-24/`: city picker (run 51553394666) and the delete-account and agreement screens (run 51556731002; the run then failed at the dispute-thread step). Registration and dispute details are still unseen on DEV; city persistence and checkout tracking/restart are unchecked. The emulator still dies in some runs (51555104571).

## Mobile P0 audit, 2026-12-26
- 96a4930 and 659e49f — docs/roadmap/device-capabilities.md, picker privacy and native configuration tests. Python device/iOS/Android suites 56 passed, 1 skipped. No local Flutter SDK, device runs or deployments. Next verify limited photo access, cancellation and upload across roles, then Android picker recovery. Keep Passkey work separate (#984).
- PR #985 follow-up: Control picker error handling and retry widget test. Four static checks passed again. Verify Flutter CI on latest head before merge.
- 4676ec2 and follow-up: linked picker limit to ImageSpec.sizeBytes. Full Python discovery 158 passed, one skipped (Gradle/keytool).

## Device P0 follow-up, 2026-12-27
- #985 merged 945c3be, 7 successful workflows including iOS 52015809819. #988 eef123c push suite passed 36 tests (52068756412). Passkey #984 already in main. No deployments.
- Check the GPS, photo and order feedback PR on its head. Track physical tests separately in docs/roadmap/device-capabilities.md. Verified links require authoritative domains and platform association files.

## Mobile device verification, 2026-12-27

- Merged #985 945c3be, #988 43b851a, #989 c3d4367 after successful checks. No production changes. Physical devices unverified.
- See docs/roadmap/device-capabilities.md for CI runs, skipped tests and P0 gates. Verify OS suggestions separately from simulated OTP input. Preserve Control production browser login. Confirm domain associations before HTTPS redirect rollout.

## Android picker recovery
- Base 64b91fd includes #990. Added shared picker recovery and simulated process-loss tests. Validate actual Android lifecycle, lock and account changes separately. No release or deployment.

## Observability integration
Branch feat/observability rebased on 8613c4b. See docs/engineering/observability/IMPLEMENTATION_MATRIX.md and FINAL_AUDIT.md. a51247d integrates current realtime, local drills and correlation. Python 164 tests with 1 skip, 52 PromQL expressions validated. No deployment. Check PR CI first, rerun Docker verification and restore with more disk, then complete consent and privacy review before enabling telemetry.
Follow-up #1011: synthetic PostgreSQL restore passed locally and on Actions 52140820798. Retest updated Grafana readiness, OTLP and opt-in settings before any deployment.
2ea5f31: Actions 52141386670 passed Grafana provisioning, Tempo redaction, service startup and restore. Next verify BFF role enforcement, replay counters, updated consent handling, Loki and all 56 expressions on current head. Recheck PR #1011 before merge.

## PR #1011 · reliability follow-up
Integrated main dfa537b in ec3c1a3. 216ff5a shares only overlapping public listings, removes raw exception logging and maps database acquisition failures to 503. Two local catalog tests passed before adding the 503 mapping. Python tests passed with one skip. Three lab trials are in docs/engineering/observability/results. The last run failed under saturation and during cold recovery. Recheck CI, including iOS runner allocation, before review. Do not release. Investigate booking pool waits and cold readiness next. No production change.
Review follow-up: the shared catalog JDBC statement now also has a 3 s timeout. Local Home tests passed (OfferCatalogServiceTest 3, DatabaseFailureTest 2). Recheck current PR checks, review and driver cancellation. Existing load evidence predates the JDBC timeout.

PR #1011 update. Disposable PG17 verified JDBC cancellation on b686bfb (200 → 503 catalog_busy in 3.107 s → 200). d343e17 merges main f89f732, keeping Beauty workspace and 499 Home operations. Python 179 tests, one skip. Recheck latest PR SHA on macOS and ci-gate. No release or deployment.

## Design system platform (2026-12-29, branch `claude/sharp-galileo-snb2u9`)

Token snapshot and generator, `zangar_design` wired to it (Pro theme too), catalog goldens and accessibility tests,
component and screen registries, `design-system.yml`, docs in `docs/design-system/`, Figma file
`7kPoFF8gwuCOJSOe2rkZzU` (variables, components, sample screens). Local: `zangar_design`, Client and Pro tests and
analyze green; Business and Control rely on CI. Not DEV- or device-verified.
The design stream owns Figma variables, the component library and `zangar_design`. Business and Control `lib/` were not
touched (PRs #1032, #1031). Blocked on owner: paid Figma plan (see `docs/design-system/FIGMA_SETUP.md`).
Next action: `docs/design-system/ROADMAP.md` item 1.

## Security & Trust (2026-12-30, PR #1050)

Batch 1 is merged (#1035, 4a715ceb; not deployed). #1050 adds security events, incidents, monitor-only fraud rules,
company member removal (V96), the Control section (dashboard, events, incidents, fraud cases, risk rules;
SECURITY_READ/MANAGE, RU/KK/EN) and `docs/security/`. Home Services and Control tests pass locally; the screens were
checked with headless captures and a fake API only, not against a running backend or DEV. Not offered: a city on a new
incident (the API has no directory of city ids). Next: Business member removal, event retention, verification,
moderation, account restrictions, privacy requests.

## Security & Trust, batch 3 (2026-12-30)

#1050 is merged (b35bd98c; not deployed). This batch adds the Business "Company members" screen with removal and the
Control history of other actions (`GET /api/v1/control/configuration-log`). Fake APIs and local tests only; registry
BZ-HS-069; the member list has no names or phones in its contract.
Open before the account deletion executor (`ZANGAR_ACCOUNT_DELETION_EXECUTE`, off) is ever enabled: its staff and
active order checks cover Home Services only, not Beauty; the Platform/Identity stream owns account deletion.

## Security & Trust, batch 4 (2026-12-30)

#1067 is merged (13830d6f; not deployed). This batch adds Control «Roles and permissions» and «Deletion requests»
(read only, `GET /api/v1/control/security/roles` and `/deletion-requests`, SECURITY_READ) and the remaining documents
in `docs/security/`. Fake APIs and local tests only. Next: event retention, verification, moderation, appeals.

## Security & Trust, batch 5 (2026-12-30)

#1075 is merged (8e063e3b; not deployed). This batch adds CSP and browser headers to the Control Web server and fixes
the order of one-time-code send limits in the Keycloak extension. Local checks only; neither is deployed. Verify on DEV:
photos and logos in Control Web, maps, CSV download, upload, `/ws`. Still open: account enumeration by response timing
where self-registration is off (needs a design), photo metadata, city scoping of operators, verification, moderation.

## Security & Trust, batch 6 (2026-12-30)

#1078 is merged (83ce6e7c; not deployed). This batch adds the company membership history to the Control company card
(AUDIT_READ) and "report review" to Business. Widget tests and local captures only; nothing run against DEV. Contract
gaps: history carries raw ids and no paging; a partner cannot read its complaints back. Still open: photo metadata,
city scoping of operators, verification center, moderation, appeals, restrictions with reason, privacy export.

Also in #1085: photos picked in the apps are cleaned of location and device metadata before upload (shared
`zangar_device`; unit tests with synthetic images, not checked on a device or browser). Still open: the same on the
server at upload confirmation, and a separately approved clean-up of already stored photos.

## Photo metadata on the server (2026-12-30)

Home Services now copies each confirmed upload (and the company logo) without location and device metadata under a new
object key and removes the uploaded original; no migration or API change. Local tests with synthetic images and an
in-memory storage only; not deployed, not run against a real bucket. Open: the same for Beauty catalog media (owner of
`services/beauty`), a separately approved clean-up of already stored photos and of originals that were never confirmed.

## Security & Trust: restrictions and appeals (V121, 2026-12-30)

Local branch, not pushed or deployed. Client and specialist restrictions have a mandatory reason, optional explanation
and expiry, history, security events and one appeal each; Control has the list and appeal decisions. A client block
refuses new orders, a specialist restriction refuses the Pro workspace. Deploy API and Control together: restricting
and lifting a specialist now require a reason. Merge after #1094 (V106-V119) so Flyway versions stay in order. Still
open: restricted-party screens in Pro/Client (API only), company restrictions (do not exist), behaviour across a city
move on several shards, DEV verification.

## Trust & Verification center (2026-12-30)

Branch work, not pushed or deployed: Home Services API and `V122__verification_center.sql`, Control tab in Security &
Trust. Local tests only. `V122` must merge after #1094 (V106-V119) and the `V121` branch; recheck
`city_move_catalog()` composition after them. Next: Business and Pro submission screens, private storage check on DEV,
owner decisions on document retention and on how specialist or business accounts are deleted.

Open gap (ZANGAR-SECURITY): account deletion never completes for a linked specialist, company member or operator and no
manual step exists, so their verification documents are not erased. Abandoned drafts keep unconfirmed uploads.

## Privacy basics (2026-12-30)

Home Services only, V123, API only, local tests, not pushed or deployed: `POST /api/v1/me/data-export` (own data as
JSON, 3 per day, recorded as a security event) and `GET /api/v1/me/legal` with `POST /api/v1/me/legal/acceptances`
(append-only version records, erased with the account; nothing requires one). The version names default to
`draft-2026-12-23`, the date of the draft texts in the apps (`ZANGAR_LEGAL_TERMS_VERSION`, `..._PRIVACY_VERSION`);
change them when the texts change. Open: Client entry points, Beauty and Identity data in the export.
The export also lists the person's restrictions, restriction appeals and verification requests and appeals, without
staff data or files. On several shards a restriction of a specialist who moved city without an appeal can be missed.

## ZANGAR-SECURITY-FRAUD: anti-fraud slice (V124, 2026-12-31)

Local commit only, not pushed or deployed. Adds `ENFORCE` for `client_booking_burst` alone (refuses a new order; off by
default), signal facts, the monitor-only `client_dispute_burst` rule, and erasure of signals and cases with the account.
Deploy API and Control together. Flyway `V124` must merge after V121-V123. Next: a Client app text for
`booking_limit_reached`, DEV verification, thresholds from monitor data.

### ZANGAR-SECURITY: anti-fraud limits known before ENFORCE is used
- Signals and cases of accounts deleted before V124 (or by an old instance during rollout) stay; removing them is a data operation that needs the owner's approval.
- The Client app shows a generic error for booking_limit_reached.
- Apply runtime grants before the new code serves, or account deletion fails on the fraud tables.

## ZANGAR-FLUTTER-DS: shared Flutter foundation for Design V3.1 (2026-12-30)

Added to `zangar_design` (additive, no screen changed): breakpoint tokens 1.1.0, window classes, reduced motion,
loading / no access / session expired states, `zTenge`, component showcase with a matrix test; readiness registry
(`docs/design-system/registry/readiness.json`, checked in CI), apps audit and port plan. No block of V3.1 is accepted,
so nothing was ported. State and next action: `docs/design-system/ZANGAR-FLUTTER-DS.md`. App agents: P1 findings for
your apps are in `docs/design-system/APPS_AUDIT.md`.

## AI Tower (ZANGAR-ORCHESTRATOR): first working increment (2026-12-30, branch `claude/lucid-knuth-r70c5x`)

Local agent management platform `services/ai-tower` with a Claude Code runner (ADR-026); piloted with real headless runs.
Not deployed, existing agent chats untouched, not complete.
Recovery of agent chats after limit stops: `docs/ai-tower/RECOVERY.md` (not yet observed on a real stop). State and next step: `docs/ai-tower/AGENT_STATE.md`.

## ZANGAR-PRO: specialist app audit and first defect fixes (2026-12-30, PR #1106)

The specialist job list lost new assignments after 200 jobs (`GET /api/v1/pro/jobs`), a cancelled photo upload was
still confirmed, and offline, Beauty push, reschedule and localisation defects. Local runs, no failures: Pro 425 passed
(64 skipped), Home Services 733 (1 skipped). Not DEV or device verified. Open findings and next actions:
`docs/production/pro/AGENT_STATE.md`.

## Customer business models (2026-12-31, documentation)

Owner approved the customer value propositions for [Beauty](docs/strategy/BUSINESS_MODEL_BEAUTY.md) and [Home Services](docs/strategy/BUSINESS_MODEL_HOME-SERVICES.md). Document commits `685b01e8` and `8aae098f`. These are product acceptance targets, not implementation claims. No code, migrations, deployments or paid resources changed; no runtime tests run. Next: ZANGAR-ORCHESTRATOR and existing domain/app/QA agents use these documents to reconcile their current tasks and acceptance criteria, without duplicating work or changing the joint launch gate. Merge only after the required CI and review.

## Marketing waves 5 and 6 (2026-12-31)

Owner of this section: agent `ZANGAR-GROWTH` (Marketing, Growth & AI Automation); state: `docs/marketing/AGENT_STATE.md`.

Merged: wave 5 (PR #1094, `9928446b`: business-funded promo codes, Pro/Business audiences, lead retention, provider adapters,
deep link server part) and wave 6 (PR #1146, `5469c56e`: Control screens, deep link landing page and app handling, Beauty
members in audiences).

DEV (2026-12-31): Home Services is on `5469c56e`, schema V120. Rehearsal run 52975024016, restore point branch
`restore-point-pre-v106-2026-12-31`, migrate run 52977977210, deploy run 52978261883. Health is 200, marketing endpoints refuse
anonymous calls, deep link association files are 404 until signing data is configured. Beauty DEV (V26, includes promo codes
V25) was migrated and deployed by the Beauty session. Smoke run 52978879716 failed because the script uploaded bytes that
are no longer a readable image; fixed in #1170, rerun 52985656449 passed on `a6756274`.

DEV verified (2026-12-31): Home Services DEV is on V131 (ZANGAR-DB). Smoke 53030689663 on `e94dc6e8` passed the marketing
checks: consents of three audiences, a business promo code on a Direct Payment order, a 0 KZT campaign whose launch is
refused, content that its author cannot approve, a synthetic partner lead, a deep link and a mock AI draft. Nothing was sent
or spent.

Not verified: marketing screens of the four apps against DEV and on a device; Beauty promo code on DEV.

Next: Beauty promo code step in the Beauty smoke (with ZANGAR-BEAUTY); app screens against DEV; referral invitations for
companies and specialists; Beauty promo administration in Control; WhatsApp consent. The Neon DEV project has 10 of 10
branches: deleting an old restore point needs the owner.

## ZANGAR-FLUTTER-DS: V3.1 foundations, porting allowed (2026-12-31)

The owner allowed every app agent to port its V3.1 screens before acceptance. `zangar_design` has the foundations
(`zangarV31Theme`, tokens 1.2.0, Golos Text): see "Porting V3.1" in `docs/design-system/COORDINATION.md`. No screen
is changed. Next: shared V3.1 components the app agents request.

Update 2026-12-31: foundations merged (#1160, `1e6dcfd0`). In review: `ZV31NavBar`, `ZV31AppBar` (root, back),
`ZV31ListRow`/`ZV31ListGroup`, line icons. Next: StatusTag, order and service cards, price bar, Search, Segmented, Avatar.

Update 2026-12-31: #1180 merged (`4b94eaa5`). In review: StatusTag, Search, Segmented, Avatar, ServiceCard, OrderCard,
PriceBar. Next: what the app agents request.

## ZANGAR-SECURITY: versioned security policies (V131, 2026-12-31)

Control, Security & Trust, Policies: versions per policy, approval by another operator, restore of an earlier text,
audit and security events. Records only: nothing enforces the texts and none is written. Home Services tests 832 (0
failed, 1 skipped) and Control tests pass locally; not DEV verified. Merge after #1148 (V130). Note:
`scripts/db_inventory.py` refuses to regenerate on `main` because `dependencies` of `run`, `review` (ai-tower) and
`specialist_service` (beauty) are not sorted in `table-ownership.yaml`; generated here with a temporary sort.

## ZANGAR-SECURITY: DEV security pass (2026-12-31)

- Merged: #1182 (V131), #1199 (metrics client), #1222. Realm with `zangar-metrics` applied on DEV (run 53044983163).
- Home Services DEV security checks: 95/95 passed (run 53075417835, `f931495f`, #1236 incident and risk-rule checks).
- #1233 (per-IP SMS limit counted the client-written address) merged and verified on DEV on 2027-01-01.
- #1254 (phone sign-in events record the edge address) merged, deployed on Identity DEV and verified on 2027-01-01.
- Verification with documents and one fraud rule opening a case: DEV run 53089584711 (`1e4155cb`), 146/146.
- Open: services on DEV need an image with #1199 before metrics can be scraped (Prometheus side: ZANGAR-SRE).
- Next: see `docs/security/AGENT_STATE_ZANGAR-SECURITY.md`.
