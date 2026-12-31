# ZANGAR-HOME-SERVICES: agent state

| Field | Value |
|---|---|
| Permanent ID | ZANGAR-HOME-SERVICES |
| Role | Home Services business direction: domain rules, backend, API contracts, cross-app integration |
| Branch | `claude/vigilant-cannon-3b760s` |
| Stage | 1 (audit) done for the backend and app wiring; stage 2 (critical defects) in progress |
| Updated | 2026-12-31 |

## Now
PR #1113: order integrity, photo confirmation outside transactions, assignment/deactivation race, review fixes. See `CHANGELOG.md`.

## Next
1. Money: estimate revision approval (H-06, needs the Client app to send `revision`).
2. QA-0021 rest: identity admin calls inside transactions.
3. Estimate approval must name the revision the client saw (backend and Client).
4. Append-only estimate history, QA-0012.
5. Favourites show unorderable services; a moved order can keep a restricted specialist; create-request replay after a move does not compare the time.

## Dependencies on other agents
| Agent / PR | Needed |
|---|---|
| ZANGAR-GROWTH, #1094 | Merge before Home money changes (`OrderMoneyRepository`) and before any Home migration (it holds V106-V119) |
| ZANGAR-DB, #1102 | Holds V120; Home Services migrations of this agent start after it |
| ZANGAR-PRO, #1106 | Fixes the 200-job cut-off of the specialist's list; not duplicated here |
| ZANGAR-CLIENT | Send `revision` with an estimate decision; show KK/EN service titles at checkout |
| ZANGAR-BUSINESS | Screens for staff invitations, roles and specialist links; KK/EN service content |

## Owner decisions needed
1. A non-fixed order can be completed without an approved estimate and then can never be paid. Require the estimate
   before completion, or allow one after it?
2. Service zones drawn in Control do not limit ordering. Enforce them? What happens to an address without a map point?

## Environment notes
Tests run locally with Docker (`dockerd`) and Testcontainers. Maven Central may answer 429; a local Gradle init
script pointing at a public mirror works and is not committed.

Waiting on ZANGAR-CLIENT: send `revision` when approving or rejecting an estimate (H-06); make it mandatory after that ships.
