# SMS providers for Kazakhstan: comparison input for the owner

Status: initial research 2026-12-01 (marketing pages only, unverified), then **verified against official vendor
documentation/pricing on 2026-12-13** (section at the end). Two providers are now implemented behind
`ZANGAR_SMS_PROVIDER` but **none is connected**: DEV still runs `fake`. Do not sign anything from the unverified
2026-12-01 table: request written quotes for contract terms (SLA, DPA, personal-data residency).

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

---

## Verified update 2026-12-13 (official vendor docs/pricing; prices as published that day)

Implemented providers (code merged, **not enabled** — activation needs the owner's vendor account + secret):

| Provider | Channels | KZ price (official) | Sender / registration | Trial / sandbox | Signup friction |
|---|---|---|---|---|---|
| **AutoCall.kz** (`autocall`) | SMS, Telegram (Gateway), WhatsApp — one API `POST /api/v1/otp/{channel}` | SMS **37.3 ₸** Bronze (any top-up), **23.25 ₸** Silver (top-up ≥30 000 ₸), **18.95 ₸** Gold (≥2 000 000 ₸); Telegram **12 / 9 / 7 ₸** delivered-only; WhatsApp vendor fee 0.1/0.05/0.01 ₸ **+ Meta $0.018 ≈ 8.22 ₸** delivered-only | SMS: pre-registered `AUTOCALL` sender, own brand in text after one-time moderation — **no own sender-ID registration**; WhatsApp: customer's own number via Meta Embedded Signup | Web demo: 2 codes/number/day, no signup; account: 100 ₸ after confirming own number | Email/phone signup + own-number confirmation, create Bearer token, optional IP allow-list. **No company/BIN or card needed for SMS/Telegram.** WhatsApp additionally needs the Meta flow below |
| **Mobizon.kz** (`mobizon`) | SMS only | Shared signer (Plan 1): Kcell **16.6 ₸**, Altel/Tele2 **19.6 ₸**, **Beeline not reachable**; own signer (Plan 2) verification tariff **10.4 ₸** (+ volume tiers −0.2 ₸) | Own alpha name: contract + registration at operators **up to 30 days**, monthly 14 500 ₸ (Kcell) / 17 400 ₸ (Beeline) / 20 800 ₸ (Altel-Tele2); misclassified "international" traffic ≈160–170 ₸/SMS | **100 ₸ bonus** after free registration (test SMS) | Free registration, enable API in panel, set IP allow-list, get API key. Own-signer path needs a contract |
| Telegram Gateway (direct) | Telegram only, `sendVerificationMessage` with own 4–8 digit code | **$0.01** per delivered code (headline; per-country price shown only in the Gateway UI — KZ rate unverified in docs), auto-refund if undelivered within TTL | No sender registration; code arrives from the official "Verification Codes" bot; free to own login number | Free self-test on the account owner's number | ⚑ Owner's personal Telegram account login + business info + **prepaid funding via Fragment** (non-refundable credits). AutoCall resells this at 7–12 ₸ with no Fragment/crypto step |
| WhatsApp Business Cloud API (direct, Meta) | WhatsApp authentication templates (Copy-code button), `kk`/`ru` supported | Per **delivered** authentication message; KZ is a standalone market since 2026-10-01 (rate increased, new auth-international rate); exact $ only in the rate-card CSV/calculator (AutoCall quotes Meta KZ ≈ $0.018) | Test number auto-created; production needs own number (SMS/voice confirmation + 6-digit 2-step PIN), display name, template approval per language; new portfolio limit 250 users/24 h | Sandbox/test number + temporary token, no company needed to start | ⚑ Owner's Facebook/Meta account + business portfolio + company verification usually required for OTP at scale + ⚑ Billing Hub payment method (no KZT currency). **Not** autonomous. BSP alternatives (Twilio/Infobip via AutoCall) add a platform fee on top of Meta pass-through |
| Twilio (Messages / Verify) | SMS, WhatsApp | Messages to KZ **$0.3382/segment**; Verify: $0.05 per successful verification + channel (SMS total ≈ **$0.3882**/successful OTP) | KZ alphanumeric sender **pre-registration required, 3 weeks** (Twilio KZ guidelines); dynamic alpha unsupported; long/short codes unsupported; numeric = best-effort, sender not preserved | Trial 30 days, no card: 100 SMS + 40 Verify units, max 5 verified recipients; test credentials with +1500555xxxx magic numbers (no real delivery) | Account + sender-ID registration via console with company proof; then paid $ |
| Infobip | SMS, WhatsApp, 2FA | SMS to KZ **€0.17 ≈ $0.184** per message (average; updated 2026-12-11); 2FA platform fee not public | Alpha sender registration required: **8 days LOCAL / 16 days INTERNATIONAL** (local needs KZ company presence, server IP, tax code); send window 09:00–21:00 UTC+5 (OTP exemption unverified); opt-in send idempotency via `messageId` (support-enabled) + DLR webhooks | 14-day trial, 15 free SMS, verified recipients only, shared `InfoSMS` sender | Account + paid balance; ~5× AutoCall Bronze SMS; best CPaaS option if a global vendor is ever required |
| Vonage | SMS, WhatsApp, Verify | KZ SMS price behind JS calculator/dashboard (not publicly quoted 2026-12-13); Verify Conversion **€0.052/$0.06084** per successful verification + messaging rates | Alpha IDs require registration (generic INFO/SMS/NOTICE prohibited); numeric not supported on Beeline; lead time/fee not stated | €2 free credit, ≤5 PIN-verified test numbers, `[FREE SMS DEMO]` suffix | Account + sales for exact KZ pricing |
| AWS End User Messaging | SMS, WhatsApp | KZ outbound **$0.27771/message** (official CSV); optional AWS OTP feature +$0.045/successful verification | KZ sender-ID registration **free but ~25 days**; form is heavy: company ID, website, address, founding members, **server IP**, proof of brand/IP, opt-in workflow 40–500 chars; long/short codes unsupported in KZ | Sandbox: $1/month spend cap, ≤10 verified destinations (KZ registration still applies) | AWS account + billing + full registration dossier; Pinpoint is end-of-support 2026-10-30 → use EUM/SNS |
| Firebase Phone Authentication | SMS (as part of Firebase Auth) | Blaze only; KZ **$0.24/SMS**, first 10/day free | Google-managed sender; region allow-list available | Spark (free) plan: Phone Auth **not applicable**; test numbers only | ⚑ Google Cloud Blaze billing account (payment method). **Rejected for ZANGAR**: it is a separate auth system, and the requirement forbids replacing Keycloak; as a pure sender it is also the most expensive option above |
| SMSC.kz | SMS/Voice/Viber/WhatsApp | National route: Kcell 17.6 ₸, Beeline 19.7 ₸, Tele2/Altel service 17.6 ₸ (transactional 12.1 ₸ is banking-specific); shared-name: Kcell 19.6 ₸ / Tele2-Altel 23.5 ₸; "international" reclassification 132–153.5 ₸ | Own sender: same operator fees as Mobizon (Kcell 14 500, Beeline 17 500, Tele2/Altel 20 800 ₸/mo), lead **15–30 calendar days** — fastest stated; full activation needs written contract after company-data check | Demo login from homepage; `cost=1` quote mode without sending; trial credit unverified | Registration form needs no BIN, but contract activation does; API login+password/apikey with IP allow-list, no idempotency (`id` explicitly "not necessarily unique"); history auto-deletion option. Viable own-seller alternative to Mobizon Plan 2; not implemented (same SmsProvider shape if needed later) |

Cross-cutting (verified): KZ operators require pre-registered alphanumeric sender IDs for international CPaaS
routes (Twilio: 3 weeks; Mobizon own signer: up to 30 days + monthly fees); promotional night curfew does not apply
to OTP/transactional routes but must be confirmed per vendor contract. Local aggregators (AutoCall shared sender,
Mobizon shared signer) exist precisely to skip that registration — at a per-SMS premium and, for Mobizon Plan 1, a
Beeline coverage hole.

### Recommendation

- **DEV (now): keep `fake` + synthetic test numbers + `DEV_TEST_LOGIN_CODE`.** It is free, autonomous, isolated from
  PROD, and every Client/Business/Pro/Control E2E keeps working. Real-number smoke tests are an optional owner step
  (AutoCall web demo is free; 100 ₸ signup bonuses at AutoCall/Mobizon cover a handful of real SMS), never a
  development blocker.
- **PROD MVP: AutoCall.kz, channel `telegram` with `sms` fallback** (or plain `sms` if messenger coverage is a
  concern): no sender-ID registration lead time, no monthly fees, billed Bronze 37.3 ₸/SMS or 12 ₸/delivered
  Telegram code, KZ company (BIN in footer), API/Home-language support (ru/kk/en), one token for all channels.
  WhatsApp can be switched on later per channel once the owner's Meta number/templates exist (~8.3 ₸/delivered code).
- **PROD at scale: Mobizon Plan 2 verification tariff (10.4 ₸)** once volume justifies ~52 700 ₸/month of signer fees
  and the ≤30-working-day registration — or the SMSC own-sender equivalent (same operator fees, 15–30 calendar days;
  OTP/service category to confirm in writing) — or direct Telegram Gateway ($0.01 headline) if Fragment funding is
  acceptable. Start the own-sender registration early; it is the long pole. Revisit when monthly OTP volume makes the
  saving exceed the fixed signer/ops cost.
- AutoCall pricing trap: the plan depends on the **last** payment size, not the balance — a small top-up drops Silver
  (23.25 ₸) back to Bronze (37.3 ₸). Keep every top-up ≥30 000 ₸ to hold Silver. AutoCall also offers a beta own
  sender (18 000 ₸/mo per operator group, LLP/SP only, lead unpublished).

### What the owner must do to activate (nothing autonomous can substitute)

1. Register at autocall.kz (own email/phone, confirm own number → 100 ₸), create an API token in the dashboard/API
   section, optionally IP-allow-list the Render egress. For Mobizon instead: mobizon.kz registration → enable API →
   IP allow-list → copy API key.
2. Put the credential into the **Render secret store** of the Identity service (never Git/GitHub): `ZANGAR_AUTOCALL_TOKEN`
   (or `ZANGAR_MOBIZON_API_KEY`), set `ZANGAR_SMS_PROVIDER=autocall` (`mobizon`), channel envs per the contract doc,
   redeploy. Keycloak aborts startup if the secret is missing/placeholder — a wrong cut-over fails closed, DEV
   (`fake` + `DEV_TEST_LOGIN_CODE`) is untouched until the env flip.
3. Top up a small balance (Bronze starts with any payment; WhatsApp additionally needs the Meta Embedded Signup +
   Billing Hub card — separate owner step, see above). Confirm the brand name moderation if `ZANGAR_AUTOCALL_BRAND` is used.
4. Run one real-number sign-in on PROD config in a staging pass (owner's own number), check audit events/metrics
   (`otp_requested`/`otp_delivery_failed` carry no number/code), then remove the test balance.
