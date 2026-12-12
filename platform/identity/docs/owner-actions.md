# Owner actions to finish Identity DEV (FREE infrastructure only; verified status as of 2026-12-02 21:40 UTC)

**No paid resource is needed or allowed.** `IDENTITY_RENDER_PLAN` must be `free`; Terraform rejects anything else. Cloudflare is no longer required for F5 (the admin plane is guarded inside Keycloak, see `free-tier.md` and `security-findings.md`). Disregard the Cloudflare/`standard`/$25 rows and section 3 below where they conflict.

No secret values appear here. "Verified" = proven by a real workflow run; "inferred" = deduced from a run; "unknown" = the agent cannot read it (the proxy returns 403 for Actions variables/secrets/environments).

## Status table
| Name | Where to get the value | Where to add it | Type | Used for | Status |
|---|---|---|---|---|---|
| `TF_CLOUD_ORGANIZATION` | HCP Terraform org name (`ADatkashov`) | Repo variables | Variable | Terraform state backend | Present, verified (plan run 46946392155) |
| `TF_API_TOKEN` | HCP Terraform user/team token | `dev` and `dev-plan` environment secrets | Secret | State access | Present, verified (plan 46946392155, apply 46878367407) |
| `NEON_API_KEY` | Neon console -> Account -> API keys | `dev` / `dev-plan` secrets | Secret | Neon project/role Terraform, `Identity DB Provision` | Present, verified (apply 46878367407, provision 46936304813) |
| `RENDER_API_KEY` | Render -> Account Settings -> API Keys | `dev` / `dev-plan` secrets | Secret | Render service Terraform, secrets/rotate workflows | Present (preflight); not yet exercised by a Render resource |
| `RENDER_OWNER_ID` | Render workspace id `tea-da7lqlk9v7es739gcjcg` (My Workspace, team) | `dev` / `dev-plan` secrets | Secret | Render provider | Present (preflight); matches the only workspace the agent sees |
| `TF_PLAN_ENCRYPTION_KEY` | any 32+ char random string | `dev` / `dev-plan` secrets | Secret | Encrypts saved plan artifact | Present, verified |
| `IDENTITY_DEPLOY_KEYCLOAK` = `true` | - | Repo variables | Variable | Switches the Render service on | **Missing** (inferred: plan 46946392155 shows "No changes") |
| `IDENTITY_RENDER_PLAN` = `free` | Always `free` (512 MB, 0.1 CPU, $0). Terraform what-if run 46964683201 accepted `plan = "free"` (1 add, 0 change, 0 destroy) | Repo variables | Variable | Render plan | **Missing** (inferred) |
| `IDENTITY_IMAGE_REPOSITORY` = `ghcr.io/adatkashov/zangar-identity` | fixed | Repo variables | Variable | Image path (digest is pinned by the deploy workflow) | **Missing** (inferred) |
| `IDENTITY_PUBLIC_HOSTNAME` = `https://zangar-identity-dev.onrender.com` | Render URL (becomes the token issuer; changing it changes every issuer) | Repo variables | Variable | `KC_HOSTNAME` | **Missing** (inferred) |
| `IDENTITY_REGISTRY_CREDENTIAL_ID` = `rgc-...` | Render registry credential (below) | Repo variables | Variable | Render pulls the private GHCR image | **Missing**; whether a Render credential already exists is **unknown** (not readable): check the list first, do not create a duplicate |
| GHCR read token (PAT classic, scope `read:packages` only) | GitHub -> Developer settings -> Tokens | Entered once in Render, never in GitHub | Secret (Render) | Render image pull | Unknown |
| GHCR package visibility | `zangar-identity` package settings | GitHub package settings | Setting | Private (needs a pull credential) or public (no credential; image has no secrets) | Private by default, unverified |
| Cloudflare account + domain | - | - | - | NOT NEEDED any more (admin guard inside Keycloak) | Dropped |

Direct links: [repo variables](https://github.com/ADatkashov/zangar/settings/variables/actions) - [repo secrets](https://github.com/ADatkashov/zangar/settings/secrets/actions) - [environments](https://github.com/ADatkashov/zangar/settings/environments) - [GHCR package settings](https://github.com/users/ADatkashov/packages/container/zangar-identity/settings) - [new classic PAT](https://github.com/settings/tokens/new) - [Render dashboard](https://dashboard.render.com) (Account Settings -> Registry Credentials / API Keys) - [Cloudflare dashboard](https://dash.cloudflare.com).

Existing Render services in the workspace belong to other projects (kunde-*, jolay-*, orleu-*, darman, jemis, feya, zairo); `zangar-identity-dev` does not exist yet. Nothing there is touched.

## 1. Render pull access to the private GHCR image (blocker for the Render service)
1. GitHub -> Settings -> Developer settings -> Personal access tokens (classic) -> new token, scope **read:packages** only, expiry 90 days. (Alternative: make the package `ghcr.io/adatkashov/zangar-identity` public; it contains no secrets, but that is your decision.)
2. Render dashboard -> Account Settings -> **Registry Credentials** -> Add: registry GitHub (ghcr.io), username `adatkashov`, the token. Copy the credential id (`rgc-...`).
3. GitHub repo -> Settings -> Variables (repository variables, not secrets):
   `IDENTITY_REGISTRY_CREDENTIAL_ID=<rgc-...>`, `IDENTITY_IMAGE_REPOSITORY=ghcr.io/adatkashov/zangar-identity`,
   `IDENTITY_RENDER_PLAN=free`, `IDENTITY_PUBLIC_HOSTNAME=https://zangar-identity-dev.onrender.com` (use your own custom domain here if Cloudflare Access is set up first),
   `IDENTITY_DEPLOY_KEYCLOAK=true`.
4. Cost check: Render Standard (1 vCPU / 2 GB) is about $25/month per instance (third-party and Render marketing pages; confirm on render.com/pricing). The Render workspace plan fee, if any, is separate.

## Startup safety by construction (any order is safe)
Terraform creates the service with placeholders. Until the real values exist Keycloak cannot start in a weak state: the placeholder DB password cannot authenticate, and the phone-OTP SPI refuses a pepper that starts with `unset-` (unit test `SettingsPlaceholderTest`), so Keycloak exits instead of running with a public pepper. Render restarts it automatically when the workflows below write the real values.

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
3. Block the direct Render hostname for admin paths: in the Render service add the env var `KC_HOSTNAME_ADMIN` is NOT sufficient (verified). Instead enable Cloudflare **Authenticated Origin Pulls** or add a Cloudflare Access service-token header check in front of Render (see `platform/identity/docs/admin-exposure.md`; `tests/test_admin_exposure.py` fails unless the direct Render URL answers 401/403/404 on every admin and management path).
4. Tell me the hostname and I run the bypass tests; F5 stays OPEN until they pass.

## 4. Real OTP delivery (PROD; code ready, activation is yours)
Two providers are implemented in the SPI (`ZANGAR_SMS_PROVIDER=autocall|mobizon`) but **nothing is connected** and DEV
keeps `fake` + `DEV_TEST_LOGIN_CODE`. Verified pricing/recommendation: `sms-providers-kazakhstan.md` (2026-12-13
update); config/env table: `sms-provider-contract.md`. Minimal activation (AutoCall path, ~15 min, no company docs):
1. Register at https://autocall.kz/en/register with your email/phone, confirm your own number (100 ₸ bonus lands).
2. Dashboard → API: create a Bearer token scoped to OTP; allow-list the Identity service egress IP if shown.
3. Render → `zangar-identity` (PROD service) → Environment (secret store, never Git): set `ZANGAR_SMS_PROVIDER=autocall`,
   `ZANGAR_AUTOCALL_TOKEN=<token>`, `ZANGAR_OTP_CHANNEL=telegram`, `ZANGAR_OTP_CHANNEL_FALLBACK=sms`
   (or `ZANGAR_OTP_CHANNEL=sms` for SMS-only). Keycloak refuses to start if the token is missing/placeholder.
4. Top up any small amount (Bronze: SMS 37.3 ₸, Telegram 12 ₸ delivered). Optional: submit brand `ZANGAR` for moderation.
5. Redeploy, sign in with your real number once, check the audit trail. WhatsApp later: connect your own number via
   the Meta Embedded Signup in AutoCall + a Billing Hub card (Meta bills ~8.22 ₸/delivered code separately).
Mobizon alternative: register at mobizon.kz (100 ₸ bonus), enable API + IP allow-list, set `ZANGAR_MOBIZON_API_KEY`
(and `ZANGAR_SMS_PROVIDER=mobizon`); own-signer Plan 2 (10.4 ₸/verification SMS) needs a contract + ≤30-day operator
registration + monthly signer fees — only worth it at volume.

## Update 2026-12-03 (DEV is live)
- IDENTITY_* variables and the registry credential are NO LONGER needed: the service exists and is deployed (see NEXT_TASK.md).
- Remaining owner steps: (a) GitHub -> Packages -> zangar-identity -> Package settings -> Change visibility -> Public (image audit passed: no secrets/PII); then run workflow `Identity Image Audit` with anonymous=true. (b) Settings -> Rules -> Rulesets -> Import `.github/rulesets/main.json`. (c) Create a personal admin with MFA and retire the bootstrap admin.
