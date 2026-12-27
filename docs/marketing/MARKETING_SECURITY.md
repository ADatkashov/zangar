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
