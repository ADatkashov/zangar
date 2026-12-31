# Deep links and attribution

The server side and the app handling exist. The feature is behind flag `marketing.deep_links` (off). Without a domain only the
custom scheme form (`zangar://l/{code}`, `zangar-business://l/{code}`) reaches the apps; `https` links need the owner's steps below.
Nothing has been checked on a device or on DEV.

## What exists
| Call | Who | Purpose |
|---|---|---|
| `GET/POST /api/v1/control/marketing/deep-links`, `POST .../{code}/deactivate` | MARKETING_READ / MARKETING_WRITE | registry: target, vertical, city, campaign, UTM, expiry, open and install totals (no Control screen yet) |
| `GET /api/v1/links/{code}` | public | target and campaign parameters |
| `POST /api/v1/links/{code}/events` `{kind: open\|install, platform: android\|ios\|web}` | public | daily counter |
| `GET /l/{code}` (`?lang=ru\|kk\|en`, else `Accept-Language`) | public | landing page: button into the app, configured store pages; no script, redirect or visitor data; 404 "not available" when the link does not resolve |
| `GET /.well-known/assetlinks.json`, `/.well-known/apple-app-site-association` | public | app association of the client app, built from configuration; 404 when unset or malformed |

Anonymous counting has its own write limit (per address, and 1000/min overall) and never uses up the signed-in ceiling. The
address is what the servlet container reports; behind a proxy that does not forward it, all visitors share one budget.
The landing page does not count a `web` open (previews and crawlers would inflate it).
A link resolves only while the flag is on, it is active and not expired, and its vertical is enabled (a Beauty link leads nowhere
while Beauty is off). Targets: `home`, `category`, `service`, `promo` (the last three need `targetRef`), `partner_signup`.
`targetRef` is not checked against the catalog, so verify it when creating a link. Campaign city and link city are independent.

## Attribution without personal data
Counters hold a code, a day, a platform and a number: no subject, IP address, device identifier or user agent. They are anonymous
and therefore can be inflated by anyone who has the link (rate limits only slow this down); do not pay partners from them. After
sign-in the app reports the source with the existing `POST /api/v1/me/marketing/attribution` (`source` = utm source, `medium`,
`campaign` = campaign id); that record is tied to the account and falls under the existing consent and deletion rules.

## Apps
- Client: `zangar://l/{code}` and, once a host is built in, `https://<domain>/l/{code}`. Works for guests; waits for the unlock and
  the session restore. `home` and `promo` (there is no promo screen) open Home, `category` the catalog on that category,
  `service` the service screen, a link of another direction that direction's catalog, `partner_signup` a note that partners use
  ZANGAR Business. Unknown targets and links that do not resolve change nothing. One `open` per followed link; the source of a
  signed-in customer goes to `/me/marketing/attribution`, a guest's is kept in memory until sign-in (lost if the app is closed).
- Business: `zangar-business://l/{code}` of a `partner_signup` link counts the open; a non-partner already lands on sign-in or
  registration. It does not claim `https` links: both apps cannot verify the same `/l/*` path.
- Pro and Control have no link targets.

## Needed from the owner
1. A domain (for example a `go.` subdomain) with HTTPS pointing at Home Services, then `ZANGAR_DEEP_LINK_BASE_URL`.
2. Android: `ZANGAR_DEEP_LINK_ANDROID_PACKAGE` (`kz.zangar.zangar_client`) and `ZANGAR_DEEP_LINK_ANDROID_SHA256` (comma-separated:
   Play App Signing key, upload or DEV key).
3. iOS: `ZANGAR_DEEP_LINK_IOS_APP_ID` (`<Team ID>.<client bundle id>`).
4. Client release builds: `python3 scripts/mobile_links.py ... --role client --link-host <domain>` (adds the verified intent filter,
   the Associated Domains entry and `deepLinkHost`). The script's other arguments concern the role's own app link host.
5. When the apps are published: `ZANGAR_DEEP_LINK_ANDROID_STORE_URL`, `ZANGAR_DEEP_LINK_IOS_STORE_URL` (https only).
6. Turn on `marketing.deep_links`.

These variables are not yet set up in the deployment configuration (Terraform).

## Not done
- Install attribution (deferred deep link): Android Play Install Referrer could carry the code and post `install` once (needs a
  plugin); iOS has no equivalent without a paid attribution vendor.
- Partner sign-up on a device without ZANGAR Business: the page offers the client app's store pages, there are none for Business.
