# ZANGAR Marketing & Growth: strategy

Status: working document (2026-12-19). Governed by CONSTITUTION.md, MASTER_STRATEGY.md and ADR 013/014.

## Goals
Acquire clients and partners, bring lapsed clients back, raise repeat orders and partner revenue, with measurable cost. One platform
for every current and future service of the super app; no marketing logic copied into verticals.

## Principles
1. **Honest numbers.** A metric appears only when real data supports it. CAC, ROAS, LTV, retention are shown as "unavailable (reason)"
   until ad-spend ingestion and cohort history exist. Attribution is best-effort and never presented as exact.
2. **Money is server-side and exact.** Integer tenge, append-only registers, idempotent operations, no retroactive edits.
3. **Consumers pay the agreed price** (ADR 013). Marketing discounts are funded explicitly by the partner, by ZANGAR, or shared; no
   hidden fees. Specialist earnings are not reduced by a ZANGAR-funded discount.
4. **Consent first.** Marketing push/SMS/email only to users who have not opted out; transactional messages are a separate class.
5. **No fake data, no dead controls.** Anything not wired is marked "not enabled" in the UI and in the matrix.
6. **Cheap first.** First-party analytics + FCM + (later) one install-attribution provider; paid ad networks only after the core works
   and the owner approves budgets.
7. **No paid campaigns or real spend** without the owner. ZANGAR Ads charging is off (flag `marketing.ads_paid`).

## Growth loops (in priority order)
1. Promo codes and first-order offers (P1). 2. Referral: invite -> first qualified order -> bonus (P2). 3. Partner promotions and free
slot offers (P1/P2). 4. Segmented push (P2). 5. Paid acquisition + A/B (P3). 6. ZANGAR Ads for partners (P4).

## Success measures (once data exists)
First-to-repeat order rate, promo redemption rate and net cost per redeemed discount, referral qualification rate, banner CTR (basis
points of impressions), partner promotion uptake. Targets are set by the owner after the first measured month; none are invented here.
