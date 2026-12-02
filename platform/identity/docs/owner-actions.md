# Owner actions to finish Identity DEV (exact steps)

Everything else is automated. Nothing below puts a secret in Git or Terraform state.

## 1. Render pull access to the private GHCR image (blocker for the Render service)
1. GitHub -> Settings -> Developer settings -> Personal access tokens (classic) -> new token, scope **read:packages** only, expiry 90 days. (Alternative: make the package `ghcr.io/adatkashov/zangar-identity` public; it contains no secrets, but that is your decision.)
2. Render dashboard -> Account Settings -> **Registry Credentials** -> Add: registry GitHub (ghcr.io), username `adatkashov`, the token. Copy the credential id (`rgc-...`).
3. GitHub repo -> Settings -> Variables (repository variables, not secrets):
   `IDENTITY_REGISTRY_CREDENTIAL_ID=<rgc-...>`, `IDENTITY_IMAGE_REPOSITORY=ghcr.io/adatkashov/zangar-identity`,
   `IDENTITY_RENDER_PLAN=standard`, `IDENTITY_PUBLIC_HOSTNAME=https://zangar-identity-dev.onrender.com` (use your own custom domain here if Cloudflare Access is set up first),
   `IDENTITY_DEPLOY_KEYCLOAK=true`.
4. Cost check: Render Standard (1 vCPU / 2 GB) is about $25/month per instance (third-party and Render marketing pages; confirm on render.com/pricing). The Render workspace plan fee, if any, is separate.

## 2. Then run, in this order (Actions -> run workflow on `main`)
1. `Terraform Plan` (environment `identity-dev`): expect `+ render_web_service` only; review it.
2. `Terraform Apply` with that plan run id.
3. `Identity Render Secrets` (generates OTP pepper and the bootstrap admin directly into Render).
4. `Identity DB Provision` mode `rotate` (new `keycloak_app` password directly into Render).
5. Render redeploys; check `https://<host>/realms/master/.well-known/openid-configuration` and `/health/ready`.
6. Render dashboard: read `KC_BOOTSTRAP_ADMIN_PASSWORD` once, log in, create a personal admin, enrol MFA (TOTP or passkey), delete the bootstrap user and both variables.

## 3. Cloudflare Access for the Admin Console (closes finding F5)
Needs a domain on Cloudflare (Access Free covers up to 50 users). Steps:
1. Add the DNS record `id-dev.<your-domain>` as a proxied CNAME to the Render hostname; add it as a custom domain in the Render service and set `IDENTITY_PUBLIC_HOSTNAME=https://id-dev.<your-domain>`.
2. Zero Trust -> Access -> Applications -> Self-hosted, hostname `id-dev.<your-domain>`, paths `/admin/*` and `/realms/master/*` plus `/realms/*/admin/*`: policy "Allow" for your admin emails with MFA required. Leave `/realms/zangar/*` (OIDC, JWKS, login, token, logout, account) outside Access.
3. Block the direct Render hostname for admin paths: in the Render service add the env var `KC_HOSTNAME_ADMIN` is NOT sufficient (verified). Instead enable Cloudflare **Authenticated Origin Pulls** or add a Cloudflare Access service-token header check in front of Render (the repo ships `platform/identity/cloudflare/` tests that fail unless `https://zangar-identity-dev.onrender.com/admin/` answers 403/404 without the Cloudflare header).
4. Tell me the hostname and I run the bypass tests; F5 stays OPEN until they pass.

## 4. Optional later
Real SMS provider (paid): choose from `sms-providers-kazakhstan.md`; nothing is connected today and the fake provider is refused outside local/dev/test.
