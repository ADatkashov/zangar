# Integration: Google Ads

Status: adapter written without access to an account and verified only against a local stub. Endpoint, fields and API version must be checked against the vendor's current documentation before the first real call.

## Configuration (environment only, never in Git)
| Variable | Meaning |
|---|---|
| `ZANGAR_GOOGLE_ADS_ENABLED` | `true` to use the live adapter |
| `ZANGAR_GOOGLE_ADS_CLIENT_ID` | OAuth client |
| `ZANGAR_GOOGLE_ADS_CLIENT_SECRET` | secret |
| `ZANGAR_GOOGLE_ADS_REFRESH_TOKEN` | secret |
| `ZANGAR_GOOGLE_ADS_DEVELOPER_TOKEN` | secret, needs Google approval |
| `ZANGAR_GOOGLE_ADS_CUSTOMER_ID` | account id without dashes |
| `ZANGAR_GOOGLE_ADS_LOGIN_CUSTOMER_ID` | manager account, optional |
| `ZANGAR_GOOGLE_ADS_PAUSED_DAILY_BUDGET_MICROS` | daily budget written on the paused campaign, in micros of the **account currency**, required |
| `ZANGAR_GOOGLE_ADS_BASE_URL / _TOKEN_URL` | defaults in application.yml; the base URL carries the API version |

Owner steps: ad account with billing, developer token approval, OAuth consent.

## What the adapter does
Creates a campaign budget and a `PAUSED` search campaign; reads cost with a GAQL query.
`POST /api/v1/control/marketing/providers/{key}/campaigns` (permission MARKETING_SPEND_CONFIRM) needs `marketing.external_providers`,
the whole spend gate (approval, `marketing.ads_paid`, budget lines, spend confirmation, no emergency stop) and a complete draft.
The network is called at most once per campaign; if the outcome is unknown the campaign stays blocked (`creation_unresolved`)
until someone checks the ad account. `GET .../cost?from&to` (up to 93 days) returns the account-wide figures in the account's
currency; they are not written to the spend journal, which stays manual.

Not done: ad groups, creatives, targeting (cities are not mapped to geo targets), activation, conversion upload, Control buttons.
