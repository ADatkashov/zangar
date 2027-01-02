# Integration: WhatsApp (Cloud API)

Status: adapter written without access to an account and verified only against a local stub. Endpoint, fields and API version must be checked against the vendor's current documentation before the first real call.

## Configuration (environment only, never in Git)
| Variable | Meaning |
|---|---|
| `ZANGAR_WHATSAPP_ENABLED` | `true` to use the live adapter |
| `ZANGAR_WHATSAPP_ACCESS_TOKEN` | secret, system user token |
| `ZANGAR_WHATSAPP_PHONE_NUMBER_ID` | id of the business phone number |
| `ZANGAR_WHATSAPP_TEMPLATE` | approved template with one body parameter |
| `ZANGAR_WHATSAPP_TEMPLATE_LANGUAGE` | default `ru`; one language per environment, per-recipient RU/KK/EN is not implemented |
| `ZANGAR_WHATSAPP_PRICE_TIYN` | required |
| `ZANGAR_WHATSAPP_MONTHLY_LIMIT_TENGE` | default 0 |
| `ZANGAR_WHATSAPP_BASE_URL` | default Graph API URL with version |

Owner steps: Meta Business verification, WhatsApp Business number, template approval.

## What must also be true before a message leaves
1. All settings above are present (otherwise `GET /api/v1/control/marketing/integrations` reports `not_configured` and the offline mock stays in place).
2. Marketing flag `marketing.external_providers` is on (Control, off by default).
3. The recipient consented to this channel, is outside quiet hours and the marketing emergency stop is not engaged.
4. The month's spend (UTC) plus the price of one message stays within the monthly limit. The default limit 0 sends nothing.
5. The service knows the recipient's address. **Today it does not**: no consumer phone number or e-mail address is stored in
   home-services, so every send ends as `no_address`. No campaign or automation calls these channels yet either.

The price is reserved before the call and returned only when the provider certainly refused. There is no retry. The weekly
frequency cap currently counts push only. Transactional messages (OTP, order notifications) do not use this adapter.
