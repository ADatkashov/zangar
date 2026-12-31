# Integration: SMS (Mobizon)

Status: adapter written without access to an account and verified only against a local stub. Endpoint, fields and API version must be checked against the vendor's current documentation before the first real call.

## Configuration (environment only, never in Git)
| Variable | Meaning |
|---|---|
| `ZANGAR_SMS_ENABLED` | `true` to use the live adapter |
| `ZANGAR_SMS_API_KEY` | secret, from the Mobizon cabinet |
| `ZANGAR_SMS_SENDER` | registered sender name, optional |
| `ZANGAR_SMS_PRICE_TIYN` | price of one message in tiyn, required; a long text is billed by the provider per segment, so set the worst case |
| `ZANGAR_SMS_MONTHLY_LIMIT_TENGE` | default 0 |
| `ZANGAR_SMS_BASE_URL` | default `https://api.mobizon.kz` |

Owner steps: contract with the provider, sender name registration in Kazakhstan, legal review of marketing SMS rules. The key travels in the request query string (the provider's API), so URLs are never logged.

## What must also be true before a message leaves
1. All settings above are present (otherwise `GET /api/v1/control/marketing/integrations` reports `not_configured` and the offline mock stays in place).
2. Marketing flag `marketing.external_providers` is on (Control, off by default).
3. The recipient consented to this channel, is outside quiet hours and the marketing emergency stop is not engaged.
4. The month's spend (UTC) plus the price of one message stays within the monthly limit. The default limit 0 sends nothing.
5. The service knows the recipient's address. **Today it does not**: no consumer phone number or e-mail address is stored in
   home-services, so every send ends as `no_address`. No campaign or automation calls these channels yet either.

The price is reserved before the call and returned only when the provider certainly refused. There is no retry. The weekly
frequency cap currently counts push only. Transactional messages (OTP, order notifications) do not use this adapter.
