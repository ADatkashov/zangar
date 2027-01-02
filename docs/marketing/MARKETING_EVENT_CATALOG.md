# Marketing event catalog (version 1)

Source of truth in code: `MarketingEvents.java` (names, version, source, allowed properties). Stored in `mkt_event`, unique per
(name, dedupe key), subject only as salted hash, unknown properties dropped. Control lists it at `GET /api/v1/control/marketing/events/catalog`.
`backend` events are emitted by the server and cannot be reported by clients; revenue and completed orders are always computed from
backend order/payment data, never from client events.

| Event | Source | Allowed properties | Status |
|---|---|---|---|
| app_open | client | source, medium, campaign | **sent** by the Client app |
| onboarding_started | client | source | catalogued; not sent (welcome is a guest screen, the endpoint needs a signed-in customer) |
| onboarding_completed | client | source | catalogued; not sent (same as onboarding_started) |
| registration_started | client | source | catalogued; not sent (guest action, indistinguishable from sign-in) |
| registration_completed | backend | source | catalogued, no emitter (no existing hook) |
| login_completed | client | method | **sent** by the Client app after a sign-in the customer just made (`phone_otp`, `passkey`, `browser`), never on session restore |
| home_viewed | client | - | **sent** by the Client app (once a day, signed in) |
| search_performed | client | category, results_count | **sent** by the Client app when the customer acts on or leaves a search (count of results; `category` only from the catalog; never the query) |
| category_viewed | client | category | **sent** by the Client app (Home Services catalog, once a day per category) |
| service_viewed | client | service | **sent** by the Client app |
| favourite_added | backend | service | catalogued, no emitter (no existing hook) |
| banner_impression | client | banner, variant, slot | **sent** by the Client app when at least half of a Home banner is on screen (`slot` = home; no variants) |
| banner_clicked | client | banner, variant, slot | **sent** by the Client app (Home banner button; `slot` = home) |
| campaign_viewed | client | campaign | catalogued; not sent (the Client app has no campaign screen) |
| promotion_viewed | client | promo | **sent** by the Client app for Home special offers (`promo` = offer id) |
| promotion_clicked | client | promo | **sent** by the Client app for Home special offers (`promo` = offer id) |
| promo_code_applied | backend | promo, discount_tenge | **emitted** by the apply endpoint |
| promo_code_rejected | backend | reason | **emitted** (also used for guess limiting) |
| referral_link_opened | client | referral | catalogued; not sent (there are no referral links) |
| referral_used | backend | referral | **emitted** with referral_registered (dedupe key uses the subject hash) |
| referral_registered | backend | referral | **emitted** when a referral code is attached |
| referral_qualified | backend | referral | **emitted** on qualification |
| referral_rewarded | backend | referral, reward_tenge | **emitted** on reward |
| booking_started | client | service | **sent** by the Client app |
| booking_created | backend | service | catalogued, no emitter (no existing hook) |
| booking_confirmed | backend | service | catalogued, no emitter (no existing hook) |
| booking_cancelled | backend | service, reason | **emitted** after commit when an order is cancelled or declined (`booking-cancelled:<order>`) |
| booking_completed | backend | service | catalogued, no emitter (no existing hook) |
| payment_method_selected | client | method | **sent** by the Client app (method kind only, `card` for online payment) |
| order_paid | backend | amount_tenge | **emitted** after commit of a confirmed payment (`order-paid:<order>`) |
| order_completed | backend | amount_tenge | catalogued, no emitter (no existing hook) |
| order_cancelled | backend | reason | catalogued, not emitted (booking_cancelled is the emitted one) |
| order_refunded | backend | amount_tenge | catalogued, no emitter (no existing hook) |
| repeat_order | backend | service | catalogued, no emitter (no existing hook) |
| review_submitted | backend | service, rating | catalogued, no emitter (no existing hook) |
| push_opened | client | campaign, category | **sent** by the Client app for a tapped push (`category` = push domain; marketing campaign pushes are not yet openable, so no `campaign`) |
| notification_opened | client | campaign, category | **sent** by the Client app for the order notification feed (`category` = order or payment) |
| partner_registered | backend | source | catalogued, no emitter (no existing hook) |
| partner_onboarding_completed | backend | source | catalogued, no emitter (no existing hook) |
| specialist_registered | backend | source | catalogued, no emitter (no existing hook) |
| specialist_activated | backend | source | catalogued, no emitter (no existing hook) |
| marketing_opt_out | backend | channel | catalogued, not emitted |

Beauty (the same Client app and endpoint, `service` = `beauty`): `search_performed`, `category_viewed`, `booking_started`
(`service` = first chosen offer id) and `payment_method_selected` (`cash`, `transfer`, `partner_qr`) are **sent** for a
signed-in customer. The Client app funnel excludes `service` = `beauty`, because the order funnel next to it has Home
Services orders only. Beauty backend events (created, completed, paid) are not sent: no service-to-service feed exists.

Naming is aligned with the existing push events (ADR 012): marketing events never reuse the transactional `order.*` push event names.
Changing a property list requires a new `version`.
Text properties must look like a code: letters, digits, `_ . : -`, up to 80 characters, not a run of 9+ digits. Anything else
(a search query, phone, e-mail) is dropped. `search_performed` never carries the query. `registration_completed`,
`booking_created/confirmed/completed`, `favourite_added`, `review_submitted`, partner and specialist events have no backend
hook yet and are not emitted; orders and money in analytics are read from order and payment data, not from events.
