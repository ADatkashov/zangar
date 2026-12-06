# Product reality matrix (source: services/home-services/api/openapi.yaml, 2026-12-06)

Stitch must reflect this. Not in the API (so NOT designed as working features): payments/payment methods, commissions, guarantees, SLA promises, free-cancellation rules, partner reviews moderation, user/partner/executor management in Control beyond the endpoints below, notifications feed, saved addresses, profile edit, search, map.

| Capability | API (implemented) | Flutter client today | Stitch | Gap |
|---|---|---|---|---|
| Service catalog + detail + slots | GET /services, /services/{id}, /slots | service_screen, schedule_screen | HS-M01 only | detail/slot/confirm screens |
| Create booking request | POST /booking-requests (status pending) | booking/ | — | design needed |
| Booking list/detail/events | GET /booking-requests, /{id}, /{id}/events | requests_tab, status_screen | SH-003 list only | detail + timeline |
| Cancel / reschedule (customer) | POST /cancel, /reschedule | status_screen | — | design needed |
| Estimate approve/reject (customer) | GET /estimates, POST approve/reject | unknown | — | design needed |
| Photos before/after (customer view) | GET /photos | unknown | — | design needed |
| Confirm completion | POST /confirm-completion | unknown | — | design needed |
| Review | GET/POST /review (rating 1-5, comment ≤1000) | review_screen | — | design needed |
| Dispute open | POST /disputes (price, quality, no_show, damage, other + description ≤1000) | unknown | — | design needed |
| Business: confirm/decline/assign/reschedule/cancel, specialists, services create/deactivate, estimates/photos/review/disputes view | /partner/* | zangar_business | BIZ-S01 dashboard | most screens |
| Pro: jobs, accept/decline, depart/arrive/start/complete, estimates propose/withdraw, photos upload/confirm | /pro/* | zangar_pro | PRO-S01 | most screens |
| Control: create partner, create specialist, booking events, open disputes list, resolve dispute | /control/* | zangar_control | CTRL-S01 | disputes ARE implemented (not «Скоро»); other Control sections not in API |

Booking statuses: pending, confirmed, declined, cancelled, assigned, accepted, en_route, arrived, in_progress, completed. Estimate: proposed/approved/rejected/withdrawn (kind estimate|extra). Photo kind: before/after/evidence. Dispute status: open/resolved/rejected.
Verification column «Flutter today» marks `unknown` where the screen exists only by filename and was not read.
