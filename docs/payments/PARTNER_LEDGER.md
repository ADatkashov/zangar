# Partner settlement in Home Services

## Deployment order

Deploy Client independently. Drain old payment writers, reconcile pending attempts and take a
database backup. Apply V43, V44 and V50 in the Home Services database with Flyway, then run grants
and check-grants. Deploy the matching backend before enabling the Business and Control screens.
Keep the provider disabled in production. Do not enable paid rates without commercial approval.
Once model 2 entries exist, roll forward with a compatible writer. Never revert to gross posting code.

The consumer v1 field commissionTenge remains constant zero for installed clients. The new
Client ignores it even with an older server. Only amountTenge may be sent as the PSP charge.
Do not enable v1 clients with nonzero fees on an older server.

## Terms and access

Control reads GET /api/v1/control/payments/rules. POST also requires finance_admin in the
signed roles claim. No account is provisioned or elevated by this change. A requestId UUID
identifies a write. To replace or disable a schedule, repeat the tier, dimensions and exact
start instant with a new requestId, reason and enabled flag. The original remains in history.
previousBps is null for the first revision of a schedule. Use explicit UTC timestamps.
Grace and promo require an end. A blank scope on a temporary rule means all Home Services.
Priority is grace, promotion, partner, category, city, home-services, global, configured fallback
(default 0). Match all filters, prefer more dimensions, later start, then higher revision.
Validity includes the start and excludes the end. Each service owns its own policy data.

At creation store recipient, commission_revision (null for fallback), bps, original amount
and original fee. Model 1 has null bps and uses historical gross payable. Model 2 posts
net payable and the fee. Capture is serialized per intent. A zero payable at 100% marks a
capture without creating a payable balance. An accrual cannot be treated as a transfer.

Control refunds should send a stable UUID Idempotency-Key per operation, including retries.
The header remains optional for old callers. Confirmed chargebacks and refunds have a positive
integer amount. Store event IDs once, reject changed replay payloads. Recompute on retained
gross, reverse the commission difference and debit only the remaining refund from the partner.
Quality complaints alone have no monetary effect. PSP adapters must correlate synchronous and
asynchronous refunds before activation. Bank transfers, post-transfer debt recovery, acquiring
invoices, fiscalization and production provider reconciliation are not connected.

## Reporting

GET /api/v1/partner/finance/report and /api/v1/control/payments/report take inclusive from/to
dates (Asia/Almaty, 1–366 days). Group by capture date with all subsequent reversals. Control
can filter by partnerId, categoryId, city and status. City and category filters follow the
current catalog. The partner endpoint derives company from membership. A model 1 fee was
outside the gross amount. Model 2 reconciliation checks retained gross against both net legs.
Null transferredTenge and acquiringTenge mean no provider evidence. Reports cover recorded
captures only. No disbursement or provider-side mismatch can be inferred from them.

## Visual evidence

Flutter harness fixtures, no live payments. See evidence/ for Business reference 11 and Control
reference 096 entry screens before changes and new report pages. First round showed a technical
rate and timestamp in Business and no empty result hint in Control. Second round formats the
percentage and date, adds the empty result and covers light and dark themes. The report pages
extend the reference flows. No assertion of device parity or production readiness.

## Dashboard totals

The Control totals endpoint uses every captured payment, including partial and full refunds.
Count GMV once per capture, subtract customer refunds for retained volume and sum the two net
ledger shares separately. Status counts remain limited to the latest register page. Business
average check is rounded from gross captures on the current Almaty date. Missing or empty
averages are unknown. The earlier calculation divided net ledger activity by unrelated completed
jobs. See evidence/kpi for Today (14), Control finance (061) and analytics (094). Two rounds
produced identical post-change images. No changes to screen status.

## Confirmations and current terms

V50 records provider evidence separately from accruals. Signed settlement.transferred
and settlement.acquiring callbacks require the payment reference, partnerId, a stable
operationRef and an integer KZT amount. A transfer identifies one allocation to one intent.
A repeated allocation cannot increment cash twice. After a refund, report any excess transfer
as partner debt separately from outstanding obligations. Recovery requires external settlement.
Acquiring costs do not change customer or partner principal. Mock confirmations exercise the
accounting paths only and do not count as real transfers. No outgoing money movement is enabled.
A real adapter must map PSP events, correlate asynchronous refunds with requests, reconcile
bank statements and verify recipient identity before activation.

Business resolves current rates for visible offers with the same priority as new intents.
Historical entries always retain the original price and terms. See evidence/receipts for
Flutter fixture captures. The second pass includes current terms and translated statuses.
