# ZANGAR-HOME-SERVICES: agent state

| Field | Value |
|---|---|
| Permanent ID | ZANGAR-HOME-SERVICES |
| Role | Home Services business direction: domain rules, backend, API contracts, cross-app integration |
| Branch | `claude/vigilant-cannon-3b760s` |
| Stage | 1 (audit) done for the backend and app wiring; stage 2 (critical defects) in progress |
| Updated | 2027-01-01 |

## Now
V136 (#1310), #1280 and #1289 are on DEV per ZANGAR-DB (rehearsal 53112440280, migrate 53112758301, deploy 53112959928). DEV Smoke 53116899879 passed (4a31e11d, after the QA script fix #1318), with the `time_off` and `unfinished_dispute` steps. DEV Smoke 53125364883 (a7ca628f, ZANGAR-QA checks) also passed estimate `previousRevisions` and the repeated Pro report. DEV Smoke 53162106124 (821f3dcd) passed the company-opened dispute, the client approval of a company estimate and the direct payment record (`company_dispute_lifecycle`, payment `received`; no money moves); its two open disputes were left for ZANGAR-CONTROL. #1358 (ZANGAR-SECURITY: dispute lock, null list items) was deployed to DEV by ZANGAR-HOME-SERVICES on the coordinator's request (deploy 53165747532, image of af446696, no migration; DEV Smoke 53166544366 passed). #1362 (ZANGAR-SRE) is on DEV too (deploy 53167488642, DEV Smoke 53168081513). The mandatory service category (#1379) is on DEV (deploy 53172500426, DEV Smoke 53173337576; DEV Demo `seed` 53173195983). The three device-fixture services without a category get one from the Device Fixtures run. The Control `scheduled` order group (#1475) and #1433 are on DEV (deploy 53225865506, DEV Smoke 53226192187); the group itself was not called on DEV. City creation and the city/banner grants (#1492) are on DEV (DB run 53238759424, deploy 53238916205, Smoke 53240386236 saves a city). Not checked on DEV: the Home block order on screen. #1280 is merged; V135 runs on DEV passed (DB 53091117682, deploy 53091302280, smoke 53091671683). #1249 (V134) is on DEV per ZANGAR-DB (deploy 53085342409, smoke 53085645195); #1266 is merged. #1219, #1225 (V132) and #1235 are on DEV per ZANGAR-DB (deploy 53073254285, smoke 53074050697); #1242 (V133) too (deploy 53075721514, smoke 53076046024).

## Next
1. DEV proof of the dispute, company price and time-off flows (QA asked).
2. Pro and Business time-off screens are with their agents; contracts sent.
3. QA-0021 is fixed (#1280); QA verifies. QA-0022 left: Business service creation (needs a client key), PushApi timeout (apps).

## Dependencies on other agents
| Agent / PR | Needed |
|---|---|
| ZANGAR-GROWTH, #1094 | Merge before Home money changes (`OrderMoneyRepository`) and before any Home migration (it holds V106-V119) |
| ZANGAR-DB, #1102 | Holds V120; Home Services migrations of this agent start after it |
| ZANGAR-PRO, #1106 | Fixes the 200-job cut-off of the specialist's list; not duplicated here |
| ZANGAR-CLIENT | Show KK/EN service titles at checkout |
| ZANGAR-BUSINESS | Screens for staff invitations, roles and specialist links; KK/EN service content |

## Owner decisions needed
1. The customer never confirms completion, so no payment record appears.
2. Service zones drawn in Control do not limit ordering. Enforce them? What about an address without a map point?

Decided 2026-12-31: a non-fixed order needs an approved final amount (variant A); a stuck order is decided by an
operator through a dispute (A1).

## Environment notes
Tests run locally with Docker (`dockerd`) and Testcontainers. Maven Central may answer 429; a local Gradle init
script pointing at a public mirror works and is not committed.
