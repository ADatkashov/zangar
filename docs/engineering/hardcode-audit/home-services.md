# Hardcode audit: Home Services backend

Scope: `services/home-services/**` except the OpenAPI contract and applied migrations. Method: pattern search over
main sources, configuration and `ops/`, with manual review of the hits. It is not a line-by-line review.
Paths below are relative to `src/main/java/com/zangar/homeservices/`.

## Found and fixed

| Category | Finding | Fix |
|---|---|---|
| Duplicated constant | `ZoneId.of("Asia/Almaty")` declared again in 7 classes (disputes, notifications x2, marketing, payments, analytics x2) next to `shared/WireTime.ZONE` | all use `WireTime.ZONE` |
| City | default city `"almaty"` in 6 classes (geo and catalog controllers, `HomeService`, `ProfileViews`, two city repositories) | `shared/Defaults.CITY` |
| Duplicated constant | supported languages `ru, kk, en` in `CatalogLanguage`, `GeoLookupService`, `MarketingPushService` | `shared/Defaults.LANGUAGES` |
| Statuses | full order status set copied in `ControlOrderListService` | `BookingLifecycle.STATUSES` |
| Role string | `"super_admin"` compared twice in `AdminService` | `OperatorRole.SUPER_ADMIN.code()` |
| URLs | public OSM URLs repeated as `@Value` fallbacks in 3 geo classes (4 places) | only `application.yml` holds the default |
| Limits | write rate limits 300 / 5000 written twice in `WriteRateLimitFilter` | the annotation uses the named constants |

Behaviour, defaults and contracts are unchanged.

## Kept, with reason

- `application*.yml`: environment values already come from environment variables with safe defaults; secrets have no
  default. `ProductionConfigGuard` refuses the public OSM servers, mock payments and a missing client allow-list in `prod`.
- Named limits next to their single use (page sizes, text lengths, photo counts, TTLs, HTTP timeouts, export caps,
  rate limits): technical or business rules with one owner. Making them configurable was not requested by any contract.
- `ReportFilter.STATUSES` (analytics) repeats the order statuses: using `BookingLifecycle` there creates a module cycle
  (`layering_quality.py` rejects it).
- `'Asia/Almaty'` inside SQL texts, and SQL `status IN (...)` lists: part of the queries.
- `@PreAuthorize` role strings (`ROLE_*`, `@operators.can(..., 'NAME')`): SpEL literals; a wrong name denies access.
- `ClientPaymentMethods` seeds test cards only when the payment provider is `mock` (refused in `prod`).
  `MockCallProvider` refuses `prod`. `MockAiProvider` marks every result as `mock`.
- `ApplicantOnboardingService`: the DEV policy fixture applies only to the `zangar-dev` issuer; the single
  "home services" business category is the only direction of this service.
- `"шт"`: default estimate unit, stored data.
- Migrations: reference data (cities, categories, home banner, settings rows).
- `ops/`: DEV URLs in `assert` statements are guards against running fixtures elsewhere; `+7701999####` numbers are the
  agreed synthetic test numbers; CI database scripts use throw-away containers. No credential literal found.

## Not fixed / needs a decision

- `AiMarketingService` wires `MockAiProvider` as the only provider, with a fixed model name and price table. A real
  provider needs an owner decision.
- The default city could come from the `city` table; that needs a schema change and the `defaultValue` contract.

## Checks (before / after)

- `gradle test`: 463 tests, 0 failures, 0 skipped / 463, 0, 0.
- `layering_quality.py`: 0 findings for Home Services after the change.
- `complexity_quality --base` and `architecture_quality.py --base`: exit 0.
- `ops/` was not changed; its tests were not run.
