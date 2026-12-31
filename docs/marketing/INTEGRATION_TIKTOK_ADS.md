# Integration: TikTok Ads

Status: adapter written without access to an account and verified only against a local stub. Endpoint, fields and API version must be checked against the vendor's current documentation before the first real call.

## Configuration (environment only, never in Git)
| Variable | Meaning |
|---|---|
| `ZANGAR_TIKTOK_ADS_ENABLED` | `true` to use the live adapter |
| `ZANGAR_TIKTOK_ADS_ACCESS_TOKEN` | secret |
| `ZANGAR_TIKTOK_ADS_ADVERTISER_ID` | advertiser account |
| `ZANGAR_TIKTOK_ADS_BASE_URL` | default `https://business-api.tiktok.com/open_api/v1.3` |

Owner steps: TikTok for Business account and developer app approval.

## What the adapter does
Creates a disabled traffic campaign without a campaign budget; reads the advertiser report.
`POST /api/v1/control/marketing/providers/{key}/campaigns` (permission MARKETING_SPEND_CONFIRM) needs `marketing.external_providers`,
the whole spend gate (approval, `marketing.ads_paid`, budget lines, spend confirmation, no emergency stop) and a complete draft.
The network is called at most once per campaign; if the outcome is unknown the campaign stays blocked (`creation_unresolved`)
until someone checks the ad account. `GET .../cost?from&to` (up to 93 days) returns the account-wide figures in the account's
currency; they are not written to the spend journal, which stays manual.

Not done: ad groups, creatives, targeting (cities are not mapped to geo targets), activation, conversion upload, Control buttons.
