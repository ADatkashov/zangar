# Deep links and attribution

Server side only. The feature is behind flag `marketing.deep_links` (off) and is not usable by people until a domain is connected
and the apps are changed.

## What exists
| Call | Who | Purpose |
|---|---|---|
| `GET/POST /api/v1/control/marketing/deep-links`, `POST .../{code}/deactivate` | MARKETING_READ / MARKETING_WRITE | registry: target, vertical, city, campaign, UTM, expiry, open and install totals (no Control screen yet) |
| `GET /api/v1/links/{code}` | public | target and campaign parameters |
| `POST /api/v1/links/{code}/events` `{kind: open\|install, platform: android\|ios\|web}` | public | daily counter |

A link resolves only while the flag is on, it is active and not expired, and its vertical is enabled (a Beauty link leads nowhere
while Beauty is off). Targets: `home`, `category`, `service`, `promo` (the last three need `targetRef`), `partner_signup`.
`targetRef` is not checked against the catalog, so verify it when creating a link. Campaign city and link city are independent.

## Attribution without personal data
Counters hold a code, a day, a platform and a number: no subject, IP address, device identifier or user agent. They are anonymous
and therefore can be inflated by anyone who has the link (rate limits only slow this down); do not pay partners from them. After
sign-in the app reports the source with the existing `POST /api/v1/me/marketing/attribution` (`source` = utm source, `medium`,
`campaign` = campaign id); that record is tied to the account and falls under the existing consent and deletion rules.

## Needed from the owner
1. A domain (for example a `go.` subdomain) serving HTTPS, routed to a small web page or redirect for `/l/{code}` (store or web
   fallback). **That page does not exist**; the service only has the API.
2. Set `ZANGAR_DEEP_LINK_BASE_URL` to the domain so Control returns full links.
3. Apple Team ID and the iOS bundle id (`APP_BUNDLE_ID` of the client app): publish
   [apple-app-site-association](deeplinks/apple-app-site-association.template.json) at
   `https://<domain>/.well-known/apple-app-site-association` (content type `application/json`, no redirect).
4. Android SHA-256 certificate fingerprints (Play App Signing key from the Play Console, plus the upload or DEV key): publish
   [assetlinks.json](deeplinks/assetlinks.template.json) at `https://<domain>/.well-known/assetlinks.json`.
5. Turn on `marketing.deep_links`.

## App-side changes (not implemented)
- Android: an `intent-filter` with `android:autoVerify="true"` for `https://<domain>/l/` in the client manifest.
- iOS: the Associated Domains entitlement `applinks:<domain>`.
- Flutter: receive the initial and later links, call resolve, post `open`, route to the target (guest mode allowed), keep the UTM
  values until sign-in and then post attribution; ignore unknown targets and show the home screen on 404.
- Install attribution (deferred deep link): Android Play Install Referrer can carry the code and then `install` is posted once;
  iOS has no equivalent without an attribution vendor, which is deferred (paid).
