# Integration: Yandex Direct

Status: adapter written without access to an account and verified only against a local stub. Endpoint, fields and API version must be checked against the vendor's current documentation before the first real call.

## Configuration (environment only, never in Git)
| Variable | Meaning |
|---|---|
| `ZANGAR_YANDEX_ADS_ENABLED` | `true` to use the live adapter |
| `ZANGAR_YANDEX_ADS_OAUTH_TOKEN` | secret |
| `ZANGAR_YANDEX_ADS_CLIENT_LOGIN` | agency client login, optional |
| `ZANGAR_YANDEX_ADS_BASE_URL` | default `https://api.direct.yandex.com/json/v5` |

Owner steps: Direct account, API access request.

## What the adapter does
**Cost report only.** Campaigns have no `yandex_ads` channel, so nothing is created there. A report that is still being built answers `report_not_ready`; repeat later.
`POST /api/v1/control/marketing/providers/{key}/campaigns` (permission MARKETING_SPEND_CONFIRM) needs `marketing.external_providers`,
the whole spend gate (approval, `marketing.ads_paid`, budget lines, spend confirmation, no emergency stop) and a complete draft.
The network is called at most once per campaign; if the outcome is unknown the campaign stays blocked (`creation_unresolved`)
until someone checks the ad account. `GET .../cost?from&to` (up to 93 days) returns the account-wide figures in the account's
currency; they are not written to the spend journal, which stays manual.

Not done: ad groups, creatives, targeting (cities are not mapped to geo targets), activation, conversion upload, Control buttons.
