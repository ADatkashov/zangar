# ADR-026: Loyalty is deferred; how it will be added

Status: accepted. Owner decision of 2026-12-30: no points and no cashback in the MVP; keep the architecture extensible and do
not build more than that now. No table, endpoint, flag or screen is added by this ADR.

## When it is built

- **Own ledger, per service.** Points are a liability, so they get an append-only ledger (earn, spend, expire, reverse) with the
  balance derived from it, in the database of the service that owns the order. Home Services and Beauty do not share tables
  or call each other synchronously; a cross-service balance would be a separate decision.
- **Not money.** Points never become a payout, a transfer or a stored-value wallet without a legal review.
- **Events that already exist.** Earning starts after a successful payment (`OrderPaid` in Home Services, the salon's payment
  confirmation in Beauty) in its own transaction, as referral qualification does: a loyalty failure must not affect money.
  Reversal follows cancellation and refund, as a promo redemption does.
- **Spending is one more discount source.** It enters the payable amount at the same place as a promo discount, with a funding
  source of BUSINESS, ZANGAR or SHARED and the same rules (ZANGAR money stays disabled until the owner enables it).
  Stacking points with a promo code is off until decided.
- **Rules are data.** Earn rates, expiry and limits are configured per city and vertical and versioned; a change never rewrites
  past ledger rows.

## Open owner decisions

Who funds points, whether they expire, whether they stack with promo codes, and whether they are shared between verticals.
