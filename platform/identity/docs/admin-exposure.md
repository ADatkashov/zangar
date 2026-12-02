# Admin Console exposure (finding F5): design and proof plan

## Facts (verified earlier, see security-findings F5)
- `hostname-admin` does not restrict access: Admin Console, Admin REST API and the master realm answer identically on every hostname that reaches the container.
- Render offers no inbound IP allow-list for a public web service, so the direct `*.onrender.com` URL always reaches Keycloak.
- Management port 9000 (`/metrics`, full health) is not published: verified 404 on the public port.
=> Cloudflare Access in front of Keycloak is NOT sufficient on its own: an attacker who knows the Render URL bypasses it.

## Target design (needs the owner's Cloudflare account/domain, not available yet)
1. Public hostname `id-dev.<domain>` proxied by Cloudflare. Access application on `/admin/*`, `/realms/master/*`, `/realms/*/admin/*` (policy: owner emails + MFA). OIDC paths of the application realm stay outside Access.
2. The origin must refuse admin/management paths unless the request carries a secret the edge adds (Cloudflare Transform Rule or Access service token header). Implementation to build next (kept out of this PR because it changes the signed image and needs a deployed origin to prove): a small reverse proxy as the container entrypoint in front of Keycloak that (a) 404s `/admin/**`, `/realms/master/**`, `/metrics`, `/health/*` except `/health/ready`, and (b) lets them through only with the secret header (stored as a Render secret, compared in constant time).
3. Admin users: personal accounts with TOTP/passkey MFA; the bootstrap admin is deleted after first use.

## Proof (automated, runs against the real deployment)
`platform/identity/tests/test_admin_exposure.py` with `IDENTITY_ORIGIN_URL` (direct Render URL) and `IDENTITY_PUBLIC_URL` (behind Access). F5 is CLOSED only when both test classes pass; until then the Admin Console must be treated as exposed to the internet behind Keycloak's own authentication, and the first deployment must not be announced as protected.
