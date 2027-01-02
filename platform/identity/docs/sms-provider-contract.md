# SMS / OTP delivery provider contract

Implement `kz.zangar.identity.otp.SmsProvider`: `id()`, `send(e164, text)` / `submit(idempotencyKey, e164, text)`
(throw `SmsException` on failure: the caller fails closed and removes the freshly issued code). Rules: never log the
text, the number, a vendor response body or a credential; use timeouts and bounded retries; credentials only from the
secret store (Render env, never Git/Terraform state/image); declare `idempotent()` honestly — a provider without
documented server-side deduplication must return `false` so ambiguous failures (timeouts) are never retried.
`Retryable` means "certainly not accepted" (in practice: refused connect, before any request was sent); any HTTP
response is ambiguous and therefore fatal. Production wiring always wraps the provider in `ResilientSmsProvider`
(destination allow-list `+7`, hourly spend budgets, duplicate suppression, circuit breaker).

The text is localized (RU/KK/EN, `OtpMessages`): at most one segment (70 characters for Cyrillic) and, for a code, exactly one run of six digits, which `VendorHttp.extractCode` and keyboard autofill rely on. Keep both rules when editing a text.

Keycloak stays authoritative for the code lifecycle: `OtpService` generates the 6-digit code, stores only a salted
HMAC (pepper), and enforces TTL/cooldown/attempt/phone/IP limits. A provider receives the code (inside the SMS text,
or as a structured `code` field with vendor OTP APIs) exactly as any SMS gateway would, and must never become the
verification authority (no vendor-side check endpoints are consulted).

## Providers implemented in this build (all disabled by default)

Selection: `ZANGAR_SMS_PROVIDER=fake|autocall|mobizon`. Default on DEV remains `fake`
(`ZANGAR_ENV=local|dev|test` only; Keycloak refuses to start with `fake` outside those environments, and refuses to
start at all with `ZANGAR_OTP_FIXED_CODE` set anywhere). Selecting a real provider without its secret aborts startup
— there is no silent fall back to `fake`. Vendor secrets set for a non-selected provider also abort startup.

| Provider id | Channel(s) | Required secret (Render env) | Optional env |
|---|---|---|---|
| `fake` | none (store-only, admin-protected test endpoint) | — | `ZANGAR_OTP_TEST_NUMBERS` + `ZANGAR_OTP_TEST_CODE` (synthetic `+7701999xxxx` only, non-production only) |
| `autocall` | `ZANGAR_OTP_CHANNEL=sms\|telegram\|whatsapp` (default `sms`) | `ZANGAR_AUTOCALL_TOKEN` (Bearer, IP-allow-list in vendor dashboard) | `ZANGAR_OTP_CHANNEL_FALLBACK=sms` (telegram → SMS on synchronous `422 no_telegram`, same code), `ZANGAR_AUTOCALL_BRAND` (sms only, ≤30 chars, vendor-moderated), `ZANGAR_AUTOCALL_LANGUAGE=ru\|kk\|en` (default `ru`; a localized code SMS overrides it with its own language), `ZANGAR_AUTOCALL_BASE_URL` (https only) |
| `mobizon` | SMS | `ZANGAR_MOBIZON_API_KEY` (IP-allow-list in vendor panel) | `ZANGAR_MOBIZON_FROM` (registered alpha name; omit = shared signer, Beeline unreachable), `ZANGAR_MOBIZON_URL` (https only) |

Notes:

- AutoCall WhatsApp `no_whatsapp` is delivered asynchronously by webhook, so it cannot fall back synchronously inside
  `send()`; the SMS-fallback-on-webhook step belongs to a future webhook receiver, not to this contract.
- Neither vendor is consulted for code verification. AutoCall's own `check` endpoint and Mobizon reports are unused.
- Delivery receipts (`status()`) are optional and currently `UNKNOWN` for both real providers; `ResilientSmsProvider`
  budgets and the circuit breaker remain the cost/attack controls.
- Test numbers (`+7701999xxxx`) must never be routed to real providers: real vendors reject them or (worse) the
  synthetic numbers belong to nobody. Keep `DEV_TEST_LOGIN_CODE` flow on `fake` for DEV E2E/screenshots.

Vendor comparison and the DEV/PROD recommendation are in `docs/sms-providers-kazakhstan.md`.

## Which address the per-IP limit counts

Behind a proxy Keycloak's connection address is the first `X-Forwarded-For` entry, which a client can write itself, so
the SMS SPI does not use it on Render: it reads `CF-Connecting-IP`, which only Cloudflare in front of Render sets.
`ZANGAR_CLIENT_IP_HEADER` names another header for a different edge; use only one that the edge overwrites or refuses from
clients. Phone sign-in, code and phone-change events record the same address. Events Keycloak raises outside these steps
(password and TOTP sign-in, logout, token refresh) still record the `X-Forwarded-For` value.
