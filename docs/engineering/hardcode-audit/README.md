# Hardcode audit, December 2026

Scope: Home Services and Beauty backends, the four apps, shared packages, Identity, infrastructure, scripts and
workflows. Method: pattern searches with manual review of the hits, not a line-by-line read. Details per area are in
the files of this directory; the rules and CI checks are in [`../HARDCODE.md`](../HARDCODE.md).

No committed secrets were found (gitleaks over the history, pattern search of the tree). The tracked Firebase client
keys are public identifiers, allowlisted in `.gitleaks.toml`.

## Open items (owner or contract decision, not changed)

| Item | Where |
|---|---|
| Android release builds are signed with the debug key | Client, Business (`android/app/build.gradle.kts`) |
| OTP limit: `dev.json` allows 50 per hour, `AGENTS.md` says 5 | `platform/identity/keycloak/realms/environments` |
| OTP SMS text is English only; the vendor adapter parses the code back from it | `platform/identity/sms-otp` |
| Push notification channel names are RU/EN only | `packages/zangar_push` |
| AI marketing has only the mock provider with a fixed model name and price table | Home Services `AiMarketingService` |
| Client service list always queries the default city, not the profile city | `apps/zangar_client` |
| Services created before this audit for non-Almaty companies keep `city = almaty` | DEV data |
| Input limits and list caps the apps mirror are not published by the API contract | Client, Control |
| Pro shows version 1.1.0, `pubspec.yaml` says 1.0.0; a dispute slot uses the phone's time zone | `apps/zangar_pro` |
| DEV URLs are repeated in workflows; moving them needs repository variables created first | `.github/workflows` |
