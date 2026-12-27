# Hardcode audit, December 2026

Scope: Home Services and Beauty backends, the four apps, shared packages, Identity, infrastructure, scripts and
workflows. Method: pattern searches with manual review of the hits, not a line-by-line read. Details per area are in
the files of this directory; the rules and CI checks are in [`../HARDCODE.md`](../HARDCODE.md).

No committed secrets were found (gitleaks over the history, pattern search of the tree). The tracked Firebase client
keys are public identifiers, allowlisted in `.gitleaks.toml`.

## Open items

The follow-up of 2026-12-26 (#973, #974 and the change that added this text) closed: debug-signed Android release builds
(see `docs/mobile/ANDROID_SIGNING.md`), the OTP limit (5 per phone per hour, DEV elevation only through the bounded
workflow), OTP SMS and push channel localization, the Client city, app versions, service-time display, shared DEV URLs
(`.github/dev.env`), app and server input limits (`tests/test_client_server_limits.py`) and the `prod` refusal of the
DEV realm and of the mock AI provider. The area files describe the state at the time of the audit.

DEV data check of 2026-12-26 (read only): every service is in Almaty, no company with services has another city, partner
applications name only Almaty and all geocoded orders lie inside it. No record was provably wrong, nothing was changed.

| Still open | Needs |
|---|---|
| Android signing keys, `android-release` environment, Play App Signing | owner, `docs/mobile/ANDROID_SIGNING.md` |
| TestFlight signing secrets are not configured, so iOS publishing is skipped | owner, `docs/mobile/IOS_OWNER_ACTIONS.md` |
| `prod` cannot start: only mock call and invite providers exist and both refuse it (fail closed) | real providers or an explicit "off" mode |
| AI marketing has only the mock provider; it is refused under `prod` | owner choice of a provider |
| AutoCall cannot send the phone-changed notice (no code in the text) | decision before AutoCall is enabled |
| Audit, payment, finance and session timestamps use the device time zone | product choice; service times use the city's |
| App input limits are tested against the Java source, not published as `maxLength` in OpenAPI | contract decision |
