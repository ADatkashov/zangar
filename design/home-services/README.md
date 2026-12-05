# ZANGAR Home Services: premium UI/UX design (Google Stitch)

Status: **IN PROGRESS. Not delivered.** Written 2026-12-05. Nothing here is a finished design.

## Stitch project (real)
- Project: `ZANGAR — Home Services Design System`, id `1020489410004847614` (private, owner account).
- The earlier project `ZANGAR • Home Services MVP` (`16529255032409221974`) and the three KUNDE projects were not touched.
- Created through the Stitch MCP (`create_project`, `create_design_system`, `generate_screen_from_text`). Nothing was imitated.

## Design systems created in Stitch (verified with `list_design_systems`)
| Concept | Asset | Seed / fonts | Mode |
|---|---|---|---|
| A Premium Minimal | `assets/5895384604621138426` | indigo `#3730A3`, Manrope + Inter, radius 12 | light |
| B Modern Urban | `assets/17611046447050749777` | emerald `#0E9F6E` + amber `#F59E0B`, Bricolage Grotesque + DM Sans, radius 12 | light |
| C Professional Luxury | `assets/4851192946933448703` | brass `#B08D57` on petrol/ink, Newsreader + Hanken Grotesk, radius 4 | dark |

## Screens actually generated
| Screen | Stitch screen id | Export |
|---|---|---|
| A1 Client Home (Concept A) | `bae311a25def486392c3d3f565f26143` | `concepts/concept-a/a1-home.png` (780x2648) |

Everything else in the brief (B/C home, catalog, service detail, checkout, tracking for each concept; the system; Client/Pro/Business/Control screens; dark mode; states) is **NOT DONE**.

## Blocker found (tooling, not product)
- `generate_screen_from_text` often exceeds the 60 s MCP client timeout. Four calls timed out (3 parallel for B/C/A home, then B home twice). The A home call returned in time and produced a screen.
- `list_screens` returns `{}` and `get_project` has no `screenInstances` for this project even though screen A exists (`get_screen` by id works). So the result of a timed-out generation cannot be discovered, and I do not know whether B/C home screens exist in Stitch. Check the project at https://stitch.withgoogle.com (project id above) and tell me which screens you see.
- Per Stitch tool docs a timed-out generation must not be blindly retried; I retried B home once and it timed out again.

## Facts from the repository audit (source of truth for what screens may claim)
Backend `services/home-services` (OpenAPI `api/openapi.yaml`, 13 operations) supports: service catalog + service detail, day slots (Asia/Almaty), create/list/get/cancel booking request (statuses `pending, confirmed, declined, cancelled`), partner list/confirm/decline requests, partner service offers (create/deactivate), control partner onboarding. Client app `apps/zangar_client` has: sign-in (native phone OTP + browser fallback), home, service, schedule, review, status, requests and profile tabs; RU/KK/EN; no Business/Pro/Control apps exist yet.
**Not in the backend (so any such design is "Blocked by backend" / "Requires product decision")**: category tree and sub-categories, search/filters/favorites, specialist profiles and reviews, photos upload, price estimate / extra works / price-change approval, live tracking/ETA/map, replace master, reschedule, disputes, payments, notifications, Pro app, Business dashboard beyond confirm/decline, Control registries, feature-flag/RBAC/audit UIs.

## Next actions
1. Owner: look at the Stitch project and report which screens exist; confirm whether to proceed with the sequence one-screen-per-call despite timeouts (each call may orphan a result).
2. If a longer-timeout path exists (Stitch web UI, or MCP timeout raised), continue: concepts B/C x5, comparison, chosen-concept iteration, system, four apps, review.
3. No Flutter changes until the design is delivered (brief, section 20).
