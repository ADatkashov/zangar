# Marketing: financial rules

1. Integer tenge (`bigint`/`long`). No floating point anywhere in discount, budget or ledger code.
2. Order price is read on the server: sum of approved estimates, else the fixed price snapshot. A "from"/negotiable price is never
   discounted at order level until an estimate is approved (quotes on "from" prices are flagged `indicative`).
3. **Discount** = fixed value or `floor(amount * percent / 100)`, capped by `maxDiscount`, never more than `amount - 1` tenge
   (the customer always pays at least 1 tenge). Minimum order amount is enforced.
4. **Funding** per promo: `platform` (ZANGAR pays all), `partner` (partner pays all), `shared` (`platformShareBps` 1..9999). Platform part
   = `floor(discount * bps / 10000)`; the partner part is the remainder, so parts always equal the discount.
5. Consumers never pay a ZANGAR fee. A discount funded by ZANGAR does not reduce the partner's or specialist's payout; a partner-funded
   discount reduces the partner's revenue only (specialist earnings unchanged unless a separate commercial agreement says otherwise).
6. **Register** `mkt_ledger_entry`: reserve, redeem, release, reverse per funding leg. Append-only (trigger). Promo columns
   `reserved_tenge`/`spent_tenge` are balances derived from it and bounded by `budget_tenge` (CHECK).
7. **Budget** is enforced under a row lock: concurrent reservations cannot exceed total limit, per-user limit or budget.
8. Cancellation before payment -> release. Full refund/cancel after payment -> reverse (spend returns to the budget, history stays).
   **Partial refund:** not reversed in this stage; documented gap, handled together with the payment hook.
9. Historical rows are never edited. A promo may be deactivated; existing reservations stand.
10. Real paid campaigns, partner ad billing and cash-out of referral bonuses require owner approval and a payment infrastructure that
    does not exist yet; they stay behind flags.
