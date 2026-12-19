# Marketing & Growth: roadmap

Order follows the owner's priorities; each item is a small PR with tests. Dates are not promised.

- **P0 Foundation (this stage):** ADR 014, schema, event catalog, flags, audit, financial rules, security model, docs.
- **P1 Core:** promo/campaign backend (done in stage 1); payment hook; Control Marketing Center UI; banner extensions (placements,
  schedule, variants, tracking); Client promo entry + checkout summary; Business promotions and moderation.
- **P2 Growth:** referral program with anti-fraud and Control-configured rewards; audience segments; marketing push (consent, quiet hours,
  frequency caps); deep links and Install Referrer attribution; free-slot offers; Pro referral/motivation screens.
- **P3 Advanced:** ad-spend import, CAC/ROAS/LTV/retention, A/B testing with sample-size guard, budgets with auto-stop, one attribution provider.
- **P4 ZANGAR Ads:** placements, moderation, partner budgets, CPC/CPM/fixed pricing model, reporting; charging stays flagged off until tariffs and payments are approved.

Dependencies: the payment hook waits for finance PRs #635-#637; Beauty integration waits for its DEV deployment.
