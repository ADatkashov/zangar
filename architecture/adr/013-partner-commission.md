# 013. Partner-funded platform commission

Accepted by owner for every service vertical. Supersedes surcharge examples and screen references.

The server determines the agreed KZT price A including approved additions, materials and
discounts. The PSP charges exactly A. No consumer or specialist commission field or fee row.
At intent creation freeze model 2, partner, applicable rule revision and integer basis points
B (0..10000, fallback 0). For cumulative successful refunds R in [0,A], including confirmed
chargebacks, retained GMV G = A − R, platform revenue C = floor((G × B + 5000)/10000),
partner entitlement P = G − C. Use widened integers. For A=15000 and illustrative B=700,
C=1050 and P=13950. Acquiring costs are separate, unknown until provider confirmation.

Append differences of successive P and C under the intent lock. Failed refunds and open
quality disputes move no funds. Reconcile confirmed bank transfers T separately.
Outstanding = max(P − T,0), debt = max(T − P,0). An accrual never proves a transfer.
Preserve historical model 1 amounts and postings (gross payable, non-reversed fee).
Drain old writers before enabling v2 and reconcile pending legacy attempts before retry.
Never roll back to a writer unaware of v2 once it has been used.

Control policy within each independently deployed service and database:
eligible active revisions match every specified dimension and UTC [start,end).
Grace (zero) precedes promotion, then partner, category, city, vertical, global,
then configured fallback. Within a tier prefer more matched dimensions, later start,
then higher revision. Record actor, reason, old/new bps and effective interval on each
change including withdrawal. Restrict writes to financial administrators and scope
partner reads to verified membership. Never expose partner economics to Pro.

Beauty adopts this contract in its own migrations and API when checkout exists.
No shared order store. Subscriptions, ads and paid tools require separate contracts.
Production requires PSP idempotency and refund correlation, reconciliation, fiscal
documents and owner approval. No live provider or payout is enabled by this decision.
