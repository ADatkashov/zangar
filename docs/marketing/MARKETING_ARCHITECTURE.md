# Marketing & Growth: architecture

See ADR 014. Module: `services/home-services/src/main/java/com/zangar/homeservices/marketing`. Migrations: `V45__marketing_foundation.sql` and later ones up to
`V104__marketing_content_library_agent_tasks.sql` ([content library](CONTENT_LIBRARY.md), [metrics](OBSERVABILITY.md)).

## Components
| Class | Responsibility |
|---|---|
| `PromoCalculator` | The only discount maths: pure integer tenge; percent rounds down; payable >= 1 tenge; funding split sums exactly |
| `PromoService` | Promo definition, eligibility, locked reservation, redeem / release / reverse, ledger legs |
| `CampaignStateMachine` / `CampaignService` | Lifecycle, approval, history, duplicate |
| `MarketingEvents` / `MarketingEventService` | Versioned event catalog, dedupe, PII-free storage (hashed subject, allow-listed props) |
| `MarketingFlags` | Backend feature flags (fail closed) |
| `MarketingOverviewService` | Dashboard from real data only; unavailable metrics listed with reasons |
| `MarketingControlController` | `/api/v1/control/marketing/**` (role control + audience zangar-control-api) |
| `MarketingConsumerController` | `/api/v1/me/marketing/**` (role consumer) |

## Data model (`mkt_*`)
`mkt_feature_flag`, `mkt_campaign` (+ `mkt_campaign_event`), `mkt_promo_code`, `mkt_promo_redemption`, `mkt_ledger_entry` (immutable
by trigger), `mkt_event` (unique per name + dedupe key). All money is `bigint` tenge. Partner scope is a nullable `partner_id`
(NULL = platform). Cities/services are arrays so a campaign spans services and regions. Runtime role grants: `ops/runtime-grants.sql`.

## Promo flow
quote (indicative for "from" prices) -> `POST /me/marketing/orders/{id}/promo` (server price: approved estimate sum, else fixed price
snapshot; row lock on the promo; unique live redemption per order) -> `redeemOrder` on payment success -> `reverseOrder` on full
refund/cancel -> `releaseOrder` if the code is removed or the order is cancelled before payment.
**Wiring pending:** `redeem/release/reverse` and the payable amount in payment-intent creation are called from `PaymentsService`
after PRs #635-#637 merge (they edit the same class). Until then reservations are real but the payment amount is unchanged.

## Events and integration
Backend emits order/promo/referral events (source of truth for revenue); clients may report only catalogued client events. Delivery to
analytics/ad providers is future work behind provider interfaces. Notifications reuse the push outbox (ADR 012).

## Multi-service, tenant, i18n
`service_code`/`services` columns carry the super-app service id. Texts for banners/offers are RU/KK/EN fields (existing banner CMS);
campaign `creative` JSON carries per-locale text. Currency is KZT; amounts are integer minor-free tenge and a `currency` column
will be added with the first non-KZT service (expand-only).

## Security
See MARKETING_SECURITY.md. Financial rules: MARKETING_FINANCIAL_RULES.md. Providers: MARKETING_PROVIDER_SETUP.md.

## API
`api/openapi.yaml` (operations `controlMarketing*`, `marketing*`); `ContractDriftTest` pins the operation set.

## Feature flags
`marketing.campaigns` (on), `marketing.promo_codes` (on), `marketing.referrals`, `marketing.push`, `marketing.ads_paid`,
`marketing.external_providers` (all off). Configuration properties: `zangar.marketing.subject-hash-salt` (set a secret value outside
DEV), `zangar.marketing.four-eyes` (campaign approver must differ from author; default false for DEV, recommended true in PROD).
