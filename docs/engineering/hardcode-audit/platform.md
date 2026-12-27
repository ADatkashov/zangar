# Hardcode audit: platform (Identity, Beauty, infrastructure, scripts, templates, spikes, workflows)

## Found
| Category | Result |
| --- | --- |
| Committed secrets | None. gitleaks 8.21.2: "no leaks found" over the 70 commits of this shallow clone (CI scans full history). Manual token/key/URL-credential patterns: only public Firebase Android API keys in `apps/*/android/app/google-services.json` (allowlisted, checked by `scripts/check_google_services.py`) and test fixtures. |
| Duplicated magic values (Beauty) | Default language `"ru"` repeated across controllers, services and repositories; list cap `LIMIT 200` 7 times (`AppointmentReadRepository`, `ReviewRepository`); push retry count 7 (3 times) and outbox lifetime 24 h (twice) in `PushWorker`. |
| Untranslated user text (Identity) | 1: the OTP SMS in `platform/identity/sms-otp/.../OtpService.java:91` is English only. |

## Fixed
- `Languages.DEFAULT`, `ListLimits.MAX_ROWS`, `PushWorker.MAX_ATTEMPTS` / `OUTBOX_TTL_HOURS`. Same values and results; no API change.

## Kept and why
- Identity: OTP rules come from the flow configuration (`OtpConfig` holds bounded owner-approved defaults), SMS spend limits from `ZANGAR_SMS_*`, provider URLs overridable by environment with vendor defaults, secrets only from the secret store with `unset-` placeholders rejected at startup. Vendor HTTP timeouts and circuit breaker values are technical constants. Theme colours are CSS custom properties; texts are in ru/kk/en bundles; the phone placeholder is an example format.
- Beauty: `almaty` / `Asia/Almaty` launch defaults (one named place each), booking horizon and grid (`BookingPolicy`), upload limits, server-side ru/kk/en push texts, FCM OAuth scope, S3 timeouts.
- Terraform: region, free plans and resource sizes are declared infrastructure with validations; Terraform secret values are placeholders only.
- Workflows and `scripts/`: DEV URLs, DEV Render service ids (`scripts/control/web_identity.py`) pin DEV-only tools to DEV on purpose; synthetic `+7701999....` fixture phones; throwaway passwords of CI containers (`identity.yml`, `identity-dr.yml`). The DEV login code is read only from the GitHub secret.
- `spikes/identity`: generated passwords, no stored secrets.

## Not fixed / needs owner
- Localizing the OTP SMS changes what users receive and `VendorHttp` parses the code out of that text; needs an owner decision on language selection.
- The DEV Identity and Home Services URLs are repeated across several workflows. Moving them to repository variables needs the variables to exist first, so it was not done.
- `platform/identity/keycloak/realms/environments/dev.json` allows 50 OTP per phone per hour while `AGENTS.md` mentions 5; one of them is stale.

## Checks (before / after)
- `services/beauty` `gradle test`: 64 tests, 0 failures, 0 skipped / 64, 0, 0.
- `scripts.layering_quality`: clean / 0 findings (beauty, home-services).
- `scripts.complexity_quality --base 91a40f8`: exit 0 after the change.
- Identity, Terraform, scripts and workflows: no files changed, their tests were not run.
