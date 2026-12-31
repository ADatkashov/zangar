# Integration: E-mail (SendGrid)

Status: adapter written without access to an account and verified only against a local stub. Endpoint, fields and API version must be checked against the vendor's current documentation before the first real call.

## Configuration (environment only, never in Git)
| Variable | Meaning |
|---|---|
| `ZANGAR_EMAIL_ENABLED` | `true` to use the live adapter |
| `ZANGAR_EMAIL_API_KEY` | secret, "Mail Send" permission only |
| `ZANGAR_EMAIL_FROM` | verified sender address |
| `ZANGAR_EMAIL_PRICE_TIYN` | required |
| `ZANGAR_EMAIL_MONTHLY_LIMIT_TENGE` | default 0 |
| `ZANGAR_EMAIL_BASE_URL` | default `https://api.sendgrid.com/v3` |

Owner steps: a domain with SPF, DKIM and DMARC records, verified sender. Plain text only; an unsubscribe link and footer are not added and are needed before real campaigns.

## What must also be true before a message leaves
1. All settings above are present (otherwise `GET /api/v1/control/marketing/integrations` reports `not_configured` and the offline mock stays in place).
2. Marketing flag `marketing.external_providers` is on (Control, off by default).
3. The recipient consented to this channel, is outside quiet hours and the marketing emergency stop is not engaged.
4. The month's spend (UTC) plus the price of one message stays within the monthly limit. The default limit 0 sends nothing.
5. The service knows the recipient's address. **Today it does not**: no consumer phone number or e-mail address is stored in
   home-services, so every send ends as `no_address`. No campaign or automation calls these channels yet either.

The price is reserved before the call and returned only when the provider certainly refused. There is no retry. The weekly
frequency cap currently counts push only. Transactional messages (OTP, order notifications) do not use this adapter.
