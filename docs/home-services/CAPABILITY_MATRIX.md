# Home Services capability and gap matrix

Audit of the code on main `169f703` (2026-12-30): backend read in full areas, apps checked for wiring only.
Statuses: IMPLEMENTED, PARTIAL, MOCK ONLY, NOT IMPLEMENTED. Nothing is marked VERIFIED or PRODUCTION READY: no
real-device or full cross-app acceptance has been done by this agent. Launch blockers outside the code:
`../../services/home-services/LAUNCH_BLOCKERS.md`; open defects: `../../quality/defects.yaml`.

| Capability | Status | Gap |
|---|---|---|
| Categories, search, filters, favourites | PARTIAL | no subcategories; Business cannot enter KK/EN content |
| Order parameters, units, add-ons | PARTIAL | add-ons are stored but the client cannot see or order them |
| Order lifecycle, confirm, assign, reassign | IMPLEMENTED | no specialist accept deadline, no-show handling or auto reassignment |
| Weekly schedules, double booking | PARTIAL | no vacations, holidays or dated exceptions; Asia/Almaty only |
| Partner onboarding, roles, isolation | PARTIAL | no branches; invite and role screens missing in Business |
| Estimates and extra work | PARTIAL | history of revisions is overwritten |
| Direct Payment Mode | IMPLEMENTED | company revenue counts confirmed direct payments |
| Online payments | MOCK ONLY | no provider (owner) |
| Reviews, moderation | PARTIAL | no company reply |
| Disputes, support | PARTIAL | the company cannot read a specialist's problem text |
| Cities and zones | PARTIAL | zones do not limit ordering |
| Realtime, chat, push | IMPLEMENTED | device delivery not verified by this agent |
| Promo codes | PARTIAL | in PR #1094 |

## Open defects found by the audit (not yet fixed)

| ID | Priority | Defect |
|---|---|---|
| H-04 | P1 | Fixed: approved extra work is added to a fixed price (`shared/OrderAmount`) |
| H-05 | P1 | Fixed: a non-fixed order is completed only with an approved estimate (`estimate_required`, owner decision 2026-12-31); DEV proof pending |
| H-06 | P1 | Fixed: a revised price is decided only with the revision the client saw |
| QA-0021 | P1 | Database connection held during object storage calls |
| H-08 | P2 | Fixed: team revenue counts confirmed direct payments; service revenue uses the agreed amount |
| H-09 | P2 | Fixed: earlier versions are kept in `previousRevisions`; checked on DEV by Smoke 53125364883 |
| H-10 | P2 | Service zones are not enforced (owner decision) |
| H-11 | P2 | Checkout shows Russian service titles to KK/EN users |
| H-12 | P3 | Legacy dispute resolve writes no Control audit |

QA-0012, QA-0022, QA-0023 and QA-0024 are registered in `quality/defects.yaml`.
