# Marketing growth analytics

Aggregates computed from stored first-party data. No names, phones, addresses or subjects are returned.

## Endpoints

Control (`MARKETING_READ`), `/api/v1/control/marketing/analytics/`: `funnels`, `summary`, `revenue`, `supply-demand`
(query `from`, `to`, `city`; default last 30 days, at most 366) and `retention` (`city`, `months` 1-12, default 6).

Company (role `business`, ADR-015), `/api/v1/partner/marketing/`:

| Operation | Permission | Roles |
|---|---|---|
| GET `stats` (money block also needs `FINANCE_READ`, else null) | `BOOKINGS_READ_ALL` | OWNER, MANAGER, VIEWER (no money) |
| GET `promos`, GET `promos/{id}/redemptions` | `FINANCE_READ` | OWNER, MANAGER |
| POST `promos`, POST `promos/{id}/deactivate` | `OFFERS_WRITE` | OWNER, MANAGER |

The company is taken from the token. A company's code is always `funding=partner`, platform share 0, bound to that company
(so it applies to its own orders only), without personal target or campaign. Platform or shared-funded codes aimed at the
company are not visible to it. Redemptions carry order id, amounts and status, never the customer. Promo operations need the
`marketing.promo_codes` flag. The discount lowers the amount the customer pays (and so the company receives). Codes are unique across
the platform, so a taken code answers 409.

## Small groups

A figure describing 1 to 4 people (customers, or companies/specialists in the Business and Pro funnels) is `null`. Zero is
shown. A part of a group (repeat, new, retained) is also `null` when its complement or the whole is 1 to 4. A payments split
by mode is withheld entirely when one mode is small. Company figures: the company's own order counts are exact (it already
sees those orders); customer-acquisition counts are suppressed. Suppression is per response: it does not defend against
comparing many overlapping periods.

## Definitions

- **City**: the city the order was placed in (`booking_request.city_id`); client events carry their own `city`. Orders
  without a city key are excluded when filtering and shown as `unknown` in supply-demand.
- **Client app funnel**: distinct app users per `app_open`, `service_viewed`, `booking_started`. Independent counts. A step
  with no recorded event is listed as unavailable (app wiring is pending).
- **Client order funnel**: orders created in the period: created, confirmed, completed, paid (completed with a successful payment).
- **Business funnels**: applications started, submitted, approved, activated; companies created, with an offer, first order,
  first completed order. Company city: profile city or any offer in the city.
- **Pro funnel**: specialists added, account linked, first assigned job, first completed job.
- **Repeat order rate**: customers with a completed order in the period who have 2+ completed orders up to its end.
- **Cohorts and retention**: cohort = month (Asia/Almaty) of the first completed order; retention N = share with a completed
  order N months later. The current month is partial.
- **Time to first order**: median hours from the first `app_open`, `registration_completed` or `login_completed` event to the
  first order. No other registration time exists, so without events it is unavailable.
- **Active customer**: acted on an order as consumer (`booking_event`) or had a client-reported event. Daily = last day of the
  period, weekly = last 7 days, monthly = last 30 days. Browsing is invisible until the apps report events.
- **Supply and demand**: today's published offers, their companies and those companies' active unrestricted specialists
  (a company in two cities counts in both), against orders created in the period.
- **Stated service value** (GMV as agreed): approved estimates, else a fixed price, of orders not cancelled or declined.
  Orders without an agreed price are counted separately.
- **Confirmed payments**: intents succeeded/refunded, dated by confirmation. Direct payments are business statements; the money
  never reaches ZANGAR.
- **Platform revenue**: commission recorded on those intents (0 in Direct Payment Mode). Order value is never revenue.
- **CTR**: only banner CTR (clicks/impressions). **CAC, CPA, ROAS, CPI, LTV**: unavailable, each with its reason.
