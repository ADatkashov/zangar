# Hardcode and secrets

Where a value belongs:

| Value | Source |
|---|---|
| Business data (prices, catalog, cities, permissions) | PostgreSQL, served by the backend API |
| Environment settings (URLs, hosts, limits that differ per deployment) | Spring `application.yml` / environment variables; apps: `lib/config.dart` with `--dart-define` |
| Secrets | GitHub Secrets and environment variables only, never the repository |
| UI text | the app's RU/KK/EN localization |
| Colours, spacing, type | `packages/zangar_design` tokens or the app palette; a one-off reference value may stay local |
| Repeated codes, statuses, time zone, defaults | one enum or typed constant |

## Checks in CI

- `scripts/hardcode_quality.py` (Architecture Gate): private keys, passwords in URLs, secret literals, URLs, environment
  hosts, phone numbers and city slugs in application code, and the backend's single sources. No baseline.
- `gitleaks` (Secret Scan): the whole history.

A justified exception is a path in the rule's `allow` list, or `hardcode-ok: <reason>` on the line. A review must be able
to tell from the reason why the value cannot come from one of the sources above.

The gate does not judge magic numbers, colours or untranslated text: a pattern cannot tell a design-reference value from
a missed token. Those stay with review. The findings of the 2026-12 audit are in `docs/engineering/hardcode-audit/`.
