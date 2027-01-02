# ADR 014: Marketing & Growth domain

Status: accepted for implementation (2026-12-19). Reversible; no deployment implied.

## Context
ZANGAR is a super app (Home Services now, Beauty next). Marketing needs one set of rules for campaigns, promo codes, referrals,
banners, attribution and experiments across all services, without copying business logic into every vertical. The Constitution
requires database-per-service and forbids cross-service SQL; it also says platform capabilities are not automatically microservices.
Today the only deployed business backend is Home Services, which already hosts banners (`home_banner`), the push outbox and the
payments/ledger code.

## Decision
1. **No new microservice yet.** The Marketing domain is a self-contained module (`com.zangar.homeservices.marketing`, tables
   prefixed `mkt_`) inside the Home Services deployment unit, the only backend that is live. The module depends on the host only
   through narrow reads (partner, offer, booking_request, estimate, payment_intent) and owns every `mkt_*` table.
2. **Extraction path.** Other verticals (Beauty) integrate by API/events, never by SQL. When a second vertical goes live, the
   module is extracted into its own service with its own database. The `mkt_*` schema, the `/api/v1/*/marketing/*` contract and the
   event catalog are designed to move unchanged; the service id (`home-services`) is a column value, not a code assumption.
3. **Server owns the money.** Clients send a code; the server derives price, eligibility and discount (`PromoCalculator`, integer
   tenge, no floating point). Reservation locks the promo row, so limits and budgets are exact under concurrency.
4. **Append-only registers.** `mkt_ledger_entry` (enforced by trigger), `mkt_campaign_event`, `mkt_event`; corrections are new rows.
5. **Feature flags are backend data** (`mkt_feature_flag`, fail closed), toggled from Control and audited via the existing
   `control_configuration_event`.
6. **Reuse, do not duplicate:** FCM/push outbox for notifications (ADR 012), existing banners CMS for placements, Control audit,
   payments ledger for settlement. Marketing never sends a push on its own path.
7. **External providers** sit behind interfaces with DEV mock/sandbox adapters that label themselves; no provider is enabled without
   owner-approved credentials (see docs/marketing/MARKETING_PROVIDER_SETUP.md).

## Consequences
+ One implementation, reusable by every vertical after extraction. + No premature infrastructure.
- Until extraction, marketing releases ride on Home Services releases (independent module, shared deploy). Accepted for the pilot.
- Payment hook (apply discount at intent creation, redeem on success, reverse on refund) must be wired after the in-flight finance PRs
  (#635-#637) merge, to avoid conflicting edits of `PaymentsService`.

## Amendment 2026-12-29
- The module now also holds budgets and the spend gate (V93), automation (V94), partner leads and market intelligence (V95).
- Read-only analytics additionally read `specialist`, `business_application(_event)`, `booking_event` and `city`; automation
  and leads also read order drafts, reviews and business applications. The module still writes only its own `mkt_*` tables,
  except that account deletion erases a person's automation jobs.
- Extraction into its own service stays the path once a second vertical is live; Beauty is not integrated yet.

## Amendment 2026-12-30: Beauty members of the Pro and Business audiences
- No service calls the other. The person's app, which already reads Beauty, names direction and city on the existing Home
  Services consent endpoints; the row lives only while consent is on. No new identity or consent store.
- This is a self-declared claim, acceptable for choosing offers only. A verified feed is left to the platform-core /
  event decision; it replaces the claim without changing the tables' meaning (see docs/marketing/MARKETING_SECURITY.md).
