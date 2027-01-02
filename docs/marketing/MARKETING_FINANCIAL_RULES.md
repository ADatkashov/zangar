# Marketing: financial rules

1. Integer tenge (`bigint`/`long`). No floating point anywhere in discount, budget or ledger code.
2. Order price is read on the server: sum of approved estimates, else the fixed price snapshot. A "from"/negotiable price is never
   discounted at order level until an estimate is approved (quotes on "from" prices are flagged `indicative`).
3. **Discount** = fixed value or `floor(amount * percent / 100)`, capped by `maxDiscount`, never more than `amount - 1` tenge
   (the customer always pays at least 1 tenge). Minimum order amount is enforced.
4. **Funding** per promo, `fundingSource` in the API: `BUSINESS` (stored `partner`, the partner pays all), `ZANGAR` (`platform`),
   `SHARED` (`platformShareBps` 1..9999). Platform part = `floor(discount * bps / 10000)`; the partner part is the remainder, so parts
   always equal the discount. Owner decision 2026-12-30: only the business funds discounts. Anything with ZANGAR money (`ZANGAR`,
   `SHARED`, and referral rewards, which are ZANGAR money) is refused (`promo_funding_disabled`, referrals `funding_disabled`) unless
   `marketing.platform_funding` is on; it is off. **Before that flag is ever enabled** a settlement leg that pays the ZANGAR part to the
   partner has to be built: none exists.
5. Consumers never pay a ZANGAR fee. A discount funded by ZANGAR does not reduce the partner's or specialist's payout; a partner-funded
   discount reduces the partner's revenue only (specialist earnings unchanged unless a separate commercial agreement says otherwise).
6. **Register** `mkt_ledger_entry`: reserve, redeem, release, reverse per funding leg. Append-only (trigger). Promo columns
   `reserved_tenge`/`spent_tenge` are balances derived from it and bounded by `budget_tenge` (CHECK).
7. **Budget** is enforced under a row lock: concurrent reservations cannot exceed total limit, per-user limit or budget.
8. Cancellation before payment -> release. Full refund of a paid order -> reverse (the use and the budget return, history stays).
   A partial refund keeps the discount spent: it was applied to the order, and the refund is capped at the money actually paid.
9. **Amount to pay** = agreed price (approved estimates, else the fixed price) minus the live discount. SQL
   `order_promo_discount(order)` is the only source: the snapshot on a paid payment, else the reserved redemption. Payment intents,
   Direct Payment Mode, returns, disputes, settlement and finance reports all work on that amount.
10. **Price changes** (an approved estimate) reprice the reservation in the same transaction: a percent follows the new price, a
    fixed amount stays, both under the cap taken when the code was applied; growth is limited to the remaining budget; below the
    minimum order the code is released. A code can be applied or removed only until money moves; an unsent payment is cancelled
    (`discount_changed`), a sent one refuses the change (`payment_in_progress`).
11. **Commission** (0% today) is computed on the amount actually paid, i.e. after the discount: the business funds the discount by
    receiving less. Direct Payment Mode takes no commission.
12. Historical rows are never edited. A promo may be deactivated; existing reservations stand.
13. Real paid campaigns, partner ad billing and cash-out of referral bonuses require owner approval and a payment infrastructure that
    does not exist yet; they stay behind flags.
