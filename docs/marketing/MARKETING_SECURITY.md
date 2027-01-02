# Marketing: security and anti-fraud

| Risk | Control | Evidence |
|---|---|---|
| Price/discount tampering | Client sends only a code; server derives amount and discount | `MarketingApiTest.promoIsApplied...` |
| Double use / replay | Unique live redemption per order; per-user and total limits; idempotent re-apply | same + `perUserLimit...` |
| Concurrent over-use | Row lock on the promo; DB CHECK `reserved+spent <= budget` | `concurrentRequests...` (10 threads) |
| Code guessing | 10 rejected attempts / 10 min / user -> 429; unknown and foreign personal codes look identical | `perUserLimit...GuessingProtection` |
| Cross-tenant access | Order must belong to the caller (404 otherwise); partner-scoped queries; redemptions expose no consumer identity | tests |
| Privilege | Every handler has exactly one role; Control needs role + audience | `EndpointAuthorizationGuardTest`, `marketingEndpointsAreControlOnly` |
| Audit | Every Control change in `control_configuration_event`; campaign history append-only | tests |
| Ledger tampering | Trigger forbids UPDATE/DELETE on `mkt_ledger_entry`; runtime role has INSERT/SELECT only | test + grants |
| PII in analytics | Subject stored as salted SHA-256; event props allow-listed per event | `MarketingDomainTest` |
| Forged backend events | Clients can report only `source=client` events | test |
| Feature misuse | Flags fail closed | test |

Not yet implemented (tracked in the matrix): referral anti-fraud (self-invite, device/phone reuse), manual review queue for suspicious
rewards, per-campaign send frequency caps and quiet hours (push stage), consent store for marketing channels, SMS/e-mail providers.
Rate limiting beyond the code-guess limiter relies on the existing write rate-limit filter.

## Marketing audiences (V111)

Three audiences: `CLIENT`, `PRO` (specialists) and `BUSINESS` (partner members). One account may be in several.

- Consent, quiet hours, weekly cap and history belong to (account, audience). The customer consent stays in `mkt_consent` and
  is the `CLIENT` one; Pro and Business live in `mkt_audience_consent`, default off. Nobody was opted in by the migration.
- Pro and Business have push consent only (`/api/v1/pro/marketing/consent`, `/api/v1/partner/marketing/consent`).
- A campaign names its audience in `audience.recipients` (default `CLIENT`); its segment must be of the same audience. It goes
  only to devices registered by that audience's app, with `data.app` set to it and `eventId = campaign:<id>`.
- Switching push off in an app's Home Services notification settings also stops marketing to that app (Beauty: see below). The emergency stop covers all audiences.
- Transactional notifications use their own outbox and preferences and never read marketing consent.
- Control sees counts only; groups below 10 people are withheld.

Segment rule fields: all audiences `orders_completed`, `days_since_last_order`, `city`, `direction`; `PRO` also `status`
(`active`, `inactive`, `restricted`); `BUSINESS` also `role` and `active_offers`.

Beauty specialists and salon accounts (their records stay in the Beauty service):

- The person's own Pro or Business app asks Beauty who they are and, only while their offers consent is on, sends
  `membership: {direction: "beauty", city}` on the consent endpoint. `mkt_audience_member` then holds the account id, the
  direction and the city, nothing else; the language is that of the registered device. Withdrawal and account deletion
  remove the row; without consent it is never stored.
- Such a member may register a device with Home Services so campaigns can reach it. Preferences, order notifications and
  every other Home Services endpoint still need real membership.
- The membership is a claim by the person's app, not verified by Home Services (it may not call Beauty). It only widens the
  offers the same person receives. Never use `direction` or `city` of these rows to grant anything of value.
- Their completed jobs are unknown here, so rules on `orders_completed`, `days_since_last_order` and `active_offers` do not
  match them; the automations about missing jobs or services read Home Services records only.

Open, needs a cross-service decision (platform-core or a Beauty event feed, ADR-014):

- A verified feed (join, leave, city change, restriction, job counts) replacing the app's claim. Until then leaving a salon
  does not remove the row; withdrawal of consent does.
- The push switch in the Beauty workspace belongs to Beauty and does not reach Home Services: offers are turned off on the
  offers screen. A central preference store would join them.
- The Beauty workspace screen declares the membership; consent given only on a Home Services screen adds none until that
  screen is opened once.

With sharding enabled, specialists and completed jobs of other shards are not visible on the primary.

