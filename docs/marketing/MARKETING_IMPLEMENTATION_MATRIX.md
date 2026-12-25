# Marketing & Growth: implementation matrix

Legend: **Backend done** = code + tests written, CI result is the evidence (see PR); **Not started**; **Partial**. No row is marked done
without evidence. Status as of 2026-12-19, stage 1 (P0 + backend core of P1).

| # | Area (task section) | Status | Evidence / gap |
|---|---|---|---|
| 3 | Domain, flags, audit, RBAC, idempotency | Backend done | ADR 014, V45, `MarketingApiTest`, `EndpointAuthorizationGuardTest` |
| 4.1 | Control dashboard API | Partial | `GET /control/marketing/overview` (real data only, unavailable metrics explained); **no Control UI yet**; filters by city/service/partner/channel not built |
| 4.2 | Campaign lifecycle | Backend done | DRAFT/SCHEDULED/ACTIVE/PAUSED/COMPLETED/ARCHIVED + CANCELLED/FAILED, approval, duplicate, history. **No scheduler** that auto-launches/completes by date; no Control UI; creatives/targeting stored as JSON, not yet delivered anywhere |
| 4.3 | Promo codes | Backend done (apply/limits/budget/funding) | fixed/percent, first/repeat, service/partner/personal, min/max, period, total/per-user limits, budget, history, deactivate. Gap: **not yet connected to payment amount** (hook pending #635-#637), partial-refund reversal, stackability rules not enforced (flag stored), mass-code generation |
| 4.4 | Referral program | Backend done (V48, #655); reward is triggered after the referee's first successful payment via an after-commit hook (`MarketingPaymentHooks`, `MarketingPaymentHookTest`); Flutter UI not started | flag `marketing.referrals` off |
| 4.3a | Promo discount applied to the payment amount | Blocked: needs an owner decision on settlement of platform-funded discounts (commission basis, partner top-up leg, refund reversal). Not wired; `redeemOrder`/`reverseOrder` are not called from payments. Until decided (owner, 2026-12-25), payment releases the reservation and a paid order accepts no new code | see PR notes |
| 4.5 | Banner CMS | Existing, partial | `home_banner` + Control screen exist (texts RU/KK/EN, city, order, deep action); missing: placements (super-app/beauty/category), schedule, targeting, variants, theme art, impression/click tracking |
| 4.6 | Segments | Not started | |
| 4.7 | Marketing push | Not started | reuse push outbox (ADR 012); needs consent store, quiet hours, frequency caps |
| 4.8 | Budgets | Partial | promo budget + reservation + ledger; campaign budget fields stored, no spend tracking / auto-stop |
| 4.9 | Attribution | Backend done (V61): append-only first-party touches (`POST /api/v1/me/marketing/attribution`), Control first/last-touch summary over succeeded payments, small groups merged; best-effort, no CAC/ROAS without ad-spend data. App-side capture (Install Referrer, deep-link params) not started | `MarketingAttributionTest` |
| 4.10 | A/B testing | Backend done (V62: deterministic stable assignment, create/start/stop, results with minimum-sample guard, no verdict while running, advisory only). App-side use and Control UI not started | PR for A/B backend |
| 5 | Business promotions | Not started | partner-scoped promo queries exist in service layer (`partnerId` filters); no partner endpoints/UI/moderation |
| 6 | ZANGAR Ads | Not started | flag `marketing.ads_paid` off, charging disabled |
| 7 | Client integration | Not started | quote/apply/release/event API ready |
| 8 | Pro | Not started | |
| 9 | Monetization rules | Documented | MARKETING_FINANCIAL_RULES.md; split + ledger implemented |
| 10 | Providers | Documented | MARKETING_PROVIDER_SETUP.md; no adapters yet |
| 11 | Event catalog | Done (catalog) | 22 events; emitters: promo_code_applied/rejected, client ingest; others pending |
| 12 | Security / anti-fraud | Partial | see MARKETING_SECURITY.md |
| 13 | Design / screenshots | Not started | no UI changed in stage 1; AGENTS.md design process applies to every screen |
| 14 | Documentation | Done (stage 1) | this folder + ADR 014 |
| 16 | Tests | Partial | domain unit tests, API/integration/concurrency/security tests for backend; Flutter, golden, E2E not started |

Not verified locally: Gradle build/JUnit (Maven Central unreachable from the dev sandbox), Flutter (not installed). Verified locally:
all 45 migrations apply on PostgreSQL 16; promo SQL paths, ledger immutability, budget CHECK and live-order uniqueness exercised by hand;
`PromoCalculator`/state machine/event catalog compiled and run with plain `javac`.
