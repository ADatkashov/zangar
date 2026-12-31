# Integration: Meta Ads

Status: adapter written without access to an account and verified only against a local stub. Endpoint, fields and API version must be checked against the vendor's current documentation before the first real call.

## Configuration (environment only, never in Git)
| Variable | Meaning |
|---|---|
| `ZANGAR_META_ADS_ENABLED` | `true` to use the live adapter |
| `ZANGAR_META_ADS_ACCESS_TOKEN` | secret, `ads_management` |
| `ZANGAR_META_ADS_ACCOUNT_ID` | digits, without `act_` |
| `ZANGAR_META_ADS_BASE_URL` | default Graph API URL with version |

Owner steps: Business verification, ad account, app review for ads permissions.

## What the adapter does
Creates a `PAUSED` traffic campaign without a budget; reads account insights.
`POST /api/v1/control/marketing/providers/{key}/campaigns` (permission MARKETING_SPEND_CONFIRM) needs `marketing.external_providers`,
the whole spend gate (approval, `marketing.ads_paid`, budget lines, spend confirmation, no emergency stop) and a complete draft.
The network is called at most once per campaign; if the outcome is unknown the campaign stays blocked (`creation_unresolved`)
until someone checks the ad account. `GET .../cost?from&to` (up to 93 days) returns the account-wide figures in the account's
currency; they are not written to the spend journal, which stays manual.

Not done: ad groups, creatives, targeting (cities are not mapped to geo targets), activation, conversion upload, Control buttons.
