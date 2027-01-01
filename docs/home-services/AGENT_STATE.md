# ZANGAR-HOME-SERVICES: agent state

| Field | Value |
|---|---|
| Permanent ID | ZANGAR-HOME-SERVICES |
| Role | Home Services business direction: domain rules, backend, API contracts, cross-app integration |
| Branch | `claude/vigilant-cannon-3b760s` |
| Stage | 1 (audit) done for the backend and app wiring; stage 2 (critical defects) in progress |
| Updated | 2026-12-31 |

## Now
Company estimate pull request. #1219 and #1225 (A1, V132) are merged, DEV deploy pending at ZANGAR-DB.

## Next
1. Specialist time off (V133), built on a local branch.
2. DEV proof with run ids for #1219, A1, company estimate and time off.
3. QA-0021 rest: identity admin calls inside transactions; estimate history (H-09, V134, in review); Control refund endpoint without audit row (QA-0012).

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
