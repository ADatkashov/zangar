# Marketing & Growth: implementation matrix

Statuses: NOT_STARTED, IN_PROGRESS, IMPLEMENTED (code, no own test), TESTED (automated tests), DEV_VERIFIED, BLOCKED_EXTERNAL,
PRODUCTION_READY. Nothing in this platform is DEV_VERIFIED or PRODUCTION_READY: it has not been deployed or run on a device.

## Status on 2026-12-29 (wave 1, migrations V92-V95)

| Area | Status | Where / gap |
|---|---|---|
| Domain, campaigns, approval, history, flags, audit | TESTED | V45, `MarketingApiTest`. Statuses have no separate REVIEW_REQUIRED/APPROVED: approval is its own axis |
| Marketing roles and permissions | TESTED | V92, ADR-016 amendment, `ControlPermissionMatrixTest`. No city/direction scope per operator |
| Budgets, spend journal, owner confirmation, spend gate, Emergency Stop, calendar | TESTED | V93, [BUDGET_POLICY.md](BUDGET_POLICY.md). Real budget defaults to 0 KZT; daily budget stored, not enforced |
| Automation engine | TESTED | V94, [AUTOMATION.md](AUTOMATION.md). Flag and worker off by default |
| Partner acquisition CRM, market intelligence | TESTED | V95, [PARTNER_ACQUISITION.md](PARTNER_ACQUISITION.md). Retention periods need an owner decision |
| Funnels, retention, repeat rate, GMV vs revenue, supply/demand | TESTED | [ANALYTICS.md](ANALYTICS.md). CAC/CPA/ROAS/CPI/LTV unavailable (no spend or cost data) |
| Event catalog (42 events) | IN_PROGRESS | [MARKETING_EVENT_CATALOG.md](MARKETING_EVENT_CATALOG.md) lists which are emitted; only the Client app sends some (`app_open`, `service_viewed`, `booking_started`) |
| Company-side marketing API (own statistics, partner-funded codes) | TESTED | Business app screens below |
| Promo codes | TESTED | discount is still not applied to the payment amount: needs the owner's settlement decision |
| Referral program | TESTED | flag off; Client screen only. Company and specialist invitations not built |
| Loyalty engine | NOT_STARTED | no points or money balances |
| Segments, marketing push, consent | TESTED | push provider not verified on DEV |
| First/last-touch attribution | TESTED | no deep links, App Links, Universal Links or install referrer in the apps |
| A/B experiments | TESTED | no app-side use |
| Content library (social, landing, e-mail/push, ad and SEO/ASO texts) | TESTED | V104, [CONTENT_LIBRARY.md](CONTENT_LIBRARY.md), `MarketingContentApiTest`. Internal only: nothing is published or sent. Control screens below; scheduled dates are not shown in the campaign calendar |
| Landing page hosting, social media publishing | NOT_STARTED | only the texts exist |
| SEO/ASO | IN_PROGRESS | metadata texts in the content library; nothing is applied to stores or pages; plan: [launch/SEO_ASO.md](launch/SEO_ASO.md) |
| Advertising provider port (Google, Meta, TikTok, Yandex) | TESTED | mock adapters only, `MarketingProviderApiTest`. Draft, validation, simulated launch behind the spend gate, sample figures labelled mock and never stored. No launch or spend method on the port. Yandex has no campaign channel (needs a migration), so its launch is always blocked. Control screen: status and dry run. BLOCKED_EXTERNAL for any real call: accounts, credentials, budget. Apple and Telegram: NOT_STARTED |
| Message channel port (push, email, SMS, WhatsApp) | TESTED | push goes through the existing `MarketingPushService`; email, SMS, WhatsApp are mocks. Consent, emergency stop, quiet hours and weekly cap apply; WhatsApp has no consent record (needs a migration), so it is always suppressed. Nothing calls the port to send yet. No templates or delivery log for mock channels. BLOCKED_EXTERNAL for real sending. Telegram: NOT_STARTED |
| Provider status and dry-run API | TESTED | `GET /control/marketing/providers`, `POST .../{key}/dry-run` (audited) |
| AI marketing agents | IN_PROGRESS | mock assistant and approvals only, see [AI_MARKETING_IMPLEMENTATION_MATRIX.md](AI_MARKETING_IMPLEMENTATION_MATRIX.md). No agent registry or AI Tower adapter |
| Control app: budgets and Emergency Stop, spend gate, calendar, automations, partner leads, market intelligence | TESTED | `flutter test` of `zangar_control`; [captures](../control/captures/marketing/README.md) use test data. No owner reference, so no visual comparison. No automation editor, lead edit or market record editing |
| Control app: growth analytics, AI agents, providers | TESTED | `marketing_growth_test.dart`; [captures](../control/captures/marketing/README.md) use test data, no owner reference. Draft-only agent tasks, provider list and dry runs. Not run against DEV |
| Control app: content library and agent task review | TESTED | `marketing_content_test.dart`; [captures](../control/captures/marketing/README.md) use test data, no owner reference, so no visual comparison. List with server filters and paging, RU/KK/EN editor, submit, approve, reject, calendar date, archive, history and versions; agent task list, approve/reject, turn into content. Cities and services are typed as codes (no picker); the campaign picker offers the first 100. Not run against DEV |
| Client app | TESTED | consent screen; no promo code entry (payment ignores discounts, so none is shown); referral screen (own code, share, copy, friend's code, counters, server terms; profile row only while the program answers); `app_open`, `service_viewed`, `booking_started` events and a `referral/code` attribution touch. `marketing_growth_test.dart`. No owner reference for these screens, so no visual comparison; [captures](../../design/verification/client/marketing-2026-12-30/) use test data. Not DEV verified. Missing: reward codes are not listed by any client endpoint; no tracked links, so no link attribution (device links refuse query parameters); no experiments use |
| Business app | TESTED | Profile → Marketing: own figures (7/30/90 days; money only with FINANCE_READ), own promo codes (list and redemptions read-only, deactivate by role). No creation form, although the API allows it: a new code would have no customer effect. Says that payments ignore discounts and the Client app has no code entry. `marketing_test.dart`; [captures](../../design/verification/business/marketing-2026-12-30/) use test data. No owner reference, so no visual comparison. Not DEV verified. Home Services only. Missing in the API: no editing or re-activation of a code, no per-service codes, no series or comparison period in statistics |
| Pro app | NOT_STARTED | |
| Beauty | IN_PROGRESS | campaigns and budgets can name it; its events and orders live in the Beauty service and are not integrated |
| Metrics, tracing, alerts for marketing | IN_PROGRESS | Micrometer counters and alert suggestions, [OBSERVABILITY.md](OBSERVABILITY.md). No scraper, alerts not loaded, no tracing |
| Launch package (Almaty) | IMPLEMENTED | [launch/](launch/ALMATY_LAUNCH_STRATEGY.md); facts and legal points need review |

## History: stage 1 (2026-12-19)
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
