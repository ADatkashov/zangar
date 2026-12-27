# Marketing event catalog (version 1)

Source of truth in code: `MarketingEvents.java` (names, version, source, allowed properties). Stored in `mkt_event`, unique per
(name, dedupe key), subject only as salted hash, unknown properties dropped. Control lists it at `GET /api/v1/control/marketing/events/catalog`.
`backend` events are emitted by the server and cannot be reported by clients; revenue and completed orders are always computed from
backend order/payment data, never from client events.

| Event | Source | Allowed properties | Status |
|---|---|---|---|
| app_open | client | source, medium, campaign | catalogued |
| registration_completed | backend | source | catalogued, emitter not wired |
| service_viewed | client | service | catalogued |
| banner_impression / banner_clicked | client | banner, variant, slot | catalogued; Client app wiring pending |
| campaign_viewed, promotion_viewed | client | campaign / promo | catalogued |
| promo_code_applied | backend | promo, discount_tenge | **emitted** by apply endpoint |
| promo_code_rejected | backend | reason | **emitted** (also used for guess limiting) |
| referral_link_opened | client | referral | catalogued |
| referral_registered / qualified / rewarded | backend | referral, reward_tenge | catalogued, referral program not built |
| booking_started | client | service | catalogued |
| booking_completed, order_paid, order_completed, order_cancelled, order_refunded, repeat_order | backend | amount_tenge / reason / service | catalogued, emitters pending payment hook |
| push_opened | client | campaign, category | catalogued |
| marketing_opt_out | backend | channel | catalogued, consent store pending |

Naming is aligned with the existing push events (ADR 012): marketing events never reuse the transactional `order.*` push event names.
Changing a property list requires a new `version`.
