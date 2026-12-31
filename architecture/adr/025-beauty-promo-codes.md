# ADR-025. Promo codes are owned by each domain service

Status: accepted (owner decision on promo funding, 2026-12-30); implemented for Beauty behind a flag that is off.

## Context
Home Services already has promo codes (`PromoService`, `PromoEligibility`, `PromoCalculator`) in its own database. Beauty
appointments need the same behaviour. Beauty is an independent service with its own database (ADR-002, ADR-024), and a
redemption must commit together with the appointment and its direct payment.

## Decision
1. Beauty implements the same promo semantics in its own schema (`beauty_promo_*`, migration `V25`): kinds, audience rules,
   total, per-user and budget limits, period, reservation under a row lock, redeem and release, append-only ledger and rate
   limiting of failed attempts. No call to Home Services and no shared table.
2. Why not a shared promo service or shared tables:
   - A reservation must be atomic with the appointment and the payment amount. Across services that needs a distributed
     transaction or a saga, which ADR-024 rules out for money.
   - Independent releases and failure isolation: a Home Services outage or migration must not stop a salon booking.
   - City moves and sharding work per domain; promo rows follow their appointments inside `beauty_db`.
   - The rules are small. Sharing code would couple the two releases; the cost of two copies is that a rule change has to be
     made twice, and the tests of each service are the guard.
3. Funding is BUSINESS, ZANGAR or SHARED in the model. Only BUSINESS is accepted: the API refuses the others and a database
   constraint enforces it. Enabling ZANGAR money needs an owner decision, accounting and a new migration.
4. A code belongs to one salon and is unique within it. It is looked up through the appointment's salon.
5. A code applies only to a fixed price. A service priced "from" has no final amount in Beauty, so it gets a preview at most.
6. A campaign that spans both directions, or a ZANGAR-funded one, is a separate future decision (a platform promotion
   registry publishing definitions to the domains, not a shared ledger).

## Consequences
- The flag `beauty.promo_codes` is not seeded, so it is off until Control switches it on. Off blocks creating, previewing and
  applying; listing, deactivating, removing, redeeming and releasing keep working.
- Cross-domain promo reporting has to aggregate two ledgers.
