# Marketing & Growth: implementation matrix

Statuses: NOT_STARTED, IN_PROGRESS, IMPLEMENTED (code, no own test), TESTED (automated tests), DEV_VERIFIED, BLOCKED_EXTERNAL,
PRODUCTION_READY. Nothing is PRODUCTION_READY. DEV_VERIFIED applies only to what the table below names: the Home Services
server API. No marketing screen has been run against DEV or on a device.

## DEV verified (2026-12-31, Home Services API, smoke run 53030689663 on `e94dc6e8`)

| Area | What the smoke checked (status of exactly this: DEV_VERIFIED) |
|---|---|
| Consent | client, specialist and business switch push marketing consent on and off; anonymous and cross-role calls are refused; audiences for all three |
| Promo codes | business-funded 10% code on a fixed-price Direct Payment order: quote, apply twice (one reservation), discount on the order, release; code deactivated |
| Spend protection | a 0 KZT paid campaign is approved and scheduled but its launch is refused (`budget_zero`, `paid_ads_disabled`, `spend_not_confirmed`); provider dry run |
| Content | RU/KK/EN draft submitted; the author cannot approve it; archived, not published |
| Partner leads | synthetic lead created and erased |
| Deep links | a guest resolves a link; it stops resolving after deactivation |
| AI agents | a draft comes from the mock provider, needs a person, and is rejected |

The checks are in `services/home-services/ops/dev_marketing.py` and `dev_marketing_center.py`; they switch the flags they need
on and put back the previous values. Everything else in the table below keeps its test-based status.

## Status by area (waves 1-6, migrations V92-V120 and Beauty V25)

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
| Promo codes | TESTED | business-funded discounts reduce the payable amount in Home Services (V106) and Beauty (V25, ADR-025): redeem on payment, reverse on full refund, repriced on estimate approval. ZANGAR and SHARED funding are refused while `marketing.platform_funding` is off. Flags `marketing.promo_codes` and `beauty.promo_codes` are off. Beauty codes do not apply to "from" prices. Not DEV verified |
| Referral program | TESTED | flag off; rewards are ZANGAR money, so it now also needs `marketing.platform_funding`. Client screen only; company and specialist invitations not built |
| Loyalty engine | NOT_STARTED | owner decision 2026-12-30: not in the MVP; extension path in ADR-026 |
| Segments, marketing push, consent | TESTED | push provider not verified on DEV |
| First/last-touch attribution | TESTED | Client reports the source of a followed deep link after sign-in; verified https links need a domain; no install referrer |
| A/B experiments | TESTED | no app-side use |
| Content library (social, landing, e-mail/push, ad and SEO/ASO texts) | TESTED | V104, [CONTENT_LIBRARY.md](CONTENT_LIBRARY.md), `MarketingContentApiTest`. Internal only: nothing is published or sent. Control screens below; scheduled dates are not shown in the campaign calendar |
| Landing page hosting, social media publishing | NOT_STARTED | only the texts exist |
| SEO/ASO | IN_PROGRESS | metadata texts in the content library; nothing is applied to stores or pages; plan: [launch/SEO_ASO.md](launch/SEO_ASO.md) |
| Advertising provider port (Google, Meta, TikTok, Yandex) | TESTED | mock adapters only, `MarketingProviderApiTest`. Draft, validation, simulated launch behind the spend gate, sample figures labelled mock and never stored. No launch or spend method on the port. Yandex has no campaign channel (needs a migration), so its launch is always blocked. Control screen: status and dry run. BLOCKED_EXTERNAL for any real call: accounts, credentials, budget. Apple and Telegram: NOT_STARTED |
| Message channel port (push, email, SMS, WhatsApp) | TESTED | push goes through the existing `MarketingPushService`; email, SMS, WhatsApp are mocks. Consent, emergency stop, quiet hours and weekly cap apply; WhatsApp has no consent record (needs a migration), so it is always suppressed. Nothing calls the port to send yet. No templates or delivery log for mock channels. BLOCKED_EXTERNAL for real sending. Telegram: NOT_STARTED |
| Provider status and dry-run API | TESTED | `GET /control/marketing/providers`, `POST .../{key}/dry-run` (audited) |
| AI marketing agents | IN_PROGRESS | mock assistant and approvals only, see [AI_MARKETING_IMPLEMENTATION_MATRIX.md](AI_MARKETING_IMPLEMENTATION_MATRIX.md). agent registry and a DEV AI Tower adapter exist; no real model |
| Control app: budgets and Emergency Stop, spend gate, calendar, automations, partner leads, market intelligence | TESTED | `flutter test` of `zangar_control`; [captures](../control/captures/marketing/README.md) use test data. No owner reference, so no visual comparison. No automation editor, lead edit or market record editing |
| Control app: growth analytics, AI agents, providers | TESTED | `marketing_growth_test.dart`; [captures](../control/captures/marketing/README.md) use test data, no owner reference. Draft-only agent tasks, provider list and dry runs. Not run against DEV |
| Control app: content library and agent task review | TESTED | `marketing_content_test.dart`; [captures](../control/captures/marketing/README.md) use test data, no owner reference, so no visual comparison. List with server filters and paging, RU/KK/EN editor, submit, approve, reject, calendar date, archive, history and versions; agent task list, approve/reject, turn into content. Cities and services are typed as codes (no picker); the campaign picker offers the first 100. Not run against DEV |
| Client app | TESTED | consent screen; promo code entry with a discounted payable amount (flag off); referral screen (own code, share, copy, friend's code, counters, server terms; profile row only while the program answers); `app_open`, `service_viewed`, `booking_started` events and a `referral/code` attribution touch. `marketing_growth_test.dart`. No owner reference for these screens, so no visual comparison; [captures](../../design/verification/client/marketing-2026-12-30/) use test data. Not DEV verified. Missing: reward codes are not listed by any client endpoint; no tracked links, so no link attribution (device links refuse query parameters); no experiments use |
| Business app | TESTED | Profile → Marketing: own figures (7/30/90 days; money only with FINANCE_READ), own promo codes (list and redemptions read-only, deactivate by role). No creation form, although the API allows it: a new code would have no customer effect. Says that payments ignore discounts and the Client app has no code entry. `marketing_test.dart`; [captures](../../design/verification/business/marketing-2026-12-30/) use test data. No owner reference, so no visual comparison. Not DEV verified. Home Services only. Missing in the API: no editing or re-activation of a code, no per-service codes, no series or comparison period in statistics |
| Pro app | TESTED | separate marketing consent and push delivery (V111). Not DEV verified, push not verified on a device |
| Beauty | IN_PROGRESS | campaigns and budgets can name it; specialists and salon accounts join the Pro/Business audiences from their app (self-declared, with consent); Client reports four Beauty events. Orders and backend events stay in the Beauty service and are not integrated. Not DEV verified; Beauty is not active in PROD |
| Pro and Business audiences | TESTED | separate consent per audience, segments, campaigns, automation, app consent screens, Control counts (V111). Beauty specialists and salons are added by their own app, unverified; no verified feed yet |
| Partner lead retention | TESTED | unprocessed leads are anonymised (or deleted) after 90 days, on by default, preliminary until legal review (V116) |
| External integration adapters (SMS, e-mail, WhatsApp, ad accounts, AI) | TESTED | off by default, stub-tested only, formats not checked against vendors; no consumer phone or e-mail is stored, so SMS/e-mail/WhatsApp cannot reach anyone (V117, V118, `INTEGRATION_*.md`) |
| Deep links | IN_PROGRESS | registry, counters (V119), landing page `/l/{code}`, association files from configuration, Client and Business handling of the custom scheme, tested locally; domain, signing fingerprints, deployment variables, install referrer and a device check are missing (`DEEP_LINKS.md`) |
| Metrics, tracing, alerts for marketing | IN_PROGRESS | Micrometer counters and alert suggestions, [OBSERVABILITY.md](OBSERVABILITY.md). No scraper, alerts not loaded, no tracing |
| Launch package (Almaty) | IMPLEMENTED | [launch/](launch/ALMATY_LAUNCH_STRATEGY.md); facts and legal points need review |

The stage 1 table (2026-12-19) was removed: its rows were superseded by the table above and are kept in git history.
