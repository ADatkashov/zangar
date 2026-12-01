# SMS providers for Kazakhstan: comparison input for the owner (no provider is connected)

Status: research on 2026-12-01 from vendor marketing/documentation pages only. **No price, delivery rate or registration rule below is verified against a contract, the operators or the regulator**; vendors disagree with each other (see "Conflicts"). Do not sign anything from this table: request written quotes.

| Candidate | Type | What the sources say | Unknown / must ask |
|---|---|---|---|
| autocall.kz | local | OTP SMS API; "from 18.95 KZT per code, all carriers" ([page](https://autocall.kz/en/sms-otp)) | API auth model, SLA, sender ID process, delivery receipts, DPA |
| Mobizon, SMSC.kz and other local aggregators | local | not covered by the searches: names only, no data gathered | everything: prices, API, sender ID handling, local data residency |
| BudgetSMS | international aggregator | from about EUR 0.17 per SMS part, depends on operator ([pricing](https://www.budgetsms.net/sms-gateway-pricing/kz/kazakhstan/)) | sender ID lead time ("2+ months" quoted on one page) |
| Messaggio | international aggregator | roughly EUR 0.30-0.37 per SMS, via account manager ([page](https://messaggio.com/sms-gateway-api/kazakhstan/)) | exact quote |
| Unimatrix | international | about USD 0.218 per message, varies by carrier ([page](https://www.unimtx.com/sms/kz)) | OTP routes, sender ID |
| Selzy | campaign tool | about USD 0.30 per SMS ([page](https://selzy.com/en/features/transactional-sms/)) | designed for campaigns, API suitability for OTP |
| Twilio / Vonage / Infobip / AWS End User Messaging | global CPaaS | Sender ID registration documented per country ([Twilio](https://www.twilio.com/en-us/guidelines/kz/sms), [AWS](https://docs.aws.amazon.com/sms-voice/latest/userguide/registrations-kazakhstan.html)); prices not gathered | price per message to KZ operators, registration fees and lead time |

## Cross-cutting facts that matter for the decision
- Alphanumeric sender IDs generally need pre-registration with the operators (Beeline, Kcell, Tele2 named); unregistered traffic may be rewritten to a generic sender or dropped; generic IDs (INFO, SMS) are prohibited; numeric sender IDs are unreliable on Beeline. Lead time quoted: about 3 weeks to 2+ months; monthly per-operator fees quoted from about EUR 34 to 40 (one aggregator page also shows USD 250/month: possibly outdated).
- Promotional traffic has a night curfew (about 21:00/22:00 to 09:00); OTP/transactional traffic should be routed as such: ask the vendor.
- Conflicts between sources: operator market shares, which operators require registration, fees. Treat all as unverified.

## Security and fraud requirements for any provider (owner checklist)
API key only from the secret store (never in the image or Terraform state), IP allow-list if offered, TLS, per-request timeout, no logging of message text, idempotent sends, delivery receipts with signed webhooks, a hard daily spend cap and alerting (SMS pumping/toll fraud), country allow-list (KZ first), and a contract clause on data processing and personal data (phone numbers) in Kazakhstan law. The SPI already limits sends per phone (5/h) and per IP (20/h) and fails closed on delivery errors.

## Decision requested from the owner
Choose 2-3 vendors for written quotes (one local aggregator, one international), then approve one. The code contract is `docs/sms-provider-contract.md`; implementation is small once credentials and a sandbox exist.
