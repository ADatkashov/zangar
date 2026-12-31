# Marketing providers: assessment and setup

Rule: MVP uses first-party analytics + FCM. A provider is enabled only with owner-approved credentials; without them the interface has
a DEV adapter that labels its output `mock` and never imitates real provider data. The table below is the assessment; the
adapters built since are listed at the end. Secrets live in the protected GitHub/Render
environments, never in Git. Flag `marketing.external_providers` stays off until then.

| Provider | Purpose | Cost | Limits / privacy | Credentials | Flutter | Backend | Testable without account | Decision |
|---|---|---|---|---|---|---|---|---|
| ZANGAR first-party events | Funnel, banners, promos | none | own data | none | HTTP | built | yes | **use now** |
| Firebase Cloud Messaging | Push | free | existing | existing | existing | existing outbox | partly | **reuse** |
| Firebase Analytics | Product analytics | free | consent needed (GDPR-like), Google processor | Firebase project (exists for FCM) | `firebase_analytics` | none | emulator | later, after consent store |
| Firebase Remote Config | Client flags | free | cache delays | Firebase project | `firebase_remote_config` | none | yes | **not needed**: backend flags already exist |
| Android Install Referrer | Install source, UTM | free | Android only, no PII | none | `play_install_referrer` | event ingest | emulator | **P2**, minimal attribution |
| AppsFlyer / Adjust | Paid-install attribution, fraud | paid per attributed install | SDK shares device ids; consent required | account + dev key | official SDKs | postback endpoint | sandbox only | **defer; choose one (not both)** when paid UA is approved |
| Google Ads / Meta Ads / TikTok Ads | Paid acquisition | media spend | policy review, conversion API needs hashed PII + consent | ad accounts, tokens | n/a (campaign mgmt is server/console) | cost import jobs | sandbox accounts | **P3**, owner approval and budget first |
| SMS / e-mail | Marketing messages | per message | consent + opt-out mandatory; KZ SMS see platform/identity docs | provider keys | n/a | sender adapters | mock | **after consent store** |

## Implemented adapters (all off by default)
`GET /api/v1/control/marketing/integrations` lists each one as `not_configured`, `disabled` or `configured` with the missing variable
names. A missing key never stops the service: the offline mock stays and a warning names the variables of an enabled integration.

| Integration | Setup |
|---|---|
| SMS (Mobizon) | [INTEGRATION_SMS.md](INTEGRATION_SMS.md) |
| E-mail (SendGrid) | [INTEGRATION_EMAIL.md](INTEGRATION_EMAIL.md) |
| WhatsApp (Cloud API) | [INTEGRATION_WHATSAPP.md](INTEGRATION_WHATSAPP.md) |
| Google Ads | [INTEGRATION_GOOGLE_ADS.md](INTEGRATION_GOOGLE_ADS.md) |
| Meta Ads | [INTEGRATION_META_ADS.md](INTEGRATION_META_ADS.md) |
| TikTok Ads | [INTEGRATION_TIKTOK_ADS.md](INTEGRATION_TIKTOK_ADS.md) |
| Yandex Direct | [INTEGRATION_YANDEX_DIRECT.md](INTEGRATION_YANDEX_DIRECT.md) |
| OpenAI / Anthropic / Gemini | [INTEGRATION_AI.md](INTEGRATION_AI.md), [OpenAI](INTEGRATION_OPENAI.md), [Anthropic](INTEGRATION_ANTHROPIC.md), [Gemini](INTEGRATION_GEMINI.md) |

The environment variables are read by the service; passing them into DEV/PROD (Terraform, protected secrets) is not done.
