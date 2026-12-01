# Identity security findings (running log)

| # | Finding | Severity | Status |
|---|---|---|---|
| F1 | Built-in `admin-cli` had Direct Access Grants enabled: any user could mint a token with a password alone, bypassing PKCE, the per-client role gate and MFA/OTP policy. | High | FIXED (`realm.json` `builtinClients`; regression `test_no_builtin_client_issues_tokens_for_a_password_grant`) |
| F2 | Stock `email`/`profile` scopes wrote PII into access tokens when requested. | Major | FIXED (userinfo-only scopes; regression test) |
| F3 | A retry could bind a client to a partial login flow without the role gate; drift check ignored step configuration. | Major | FIXED (config-aware drift, apply refuses; regression test) |
| F4 | Keycloak's PostgreSQL role was a superuser in the local stack (image default), unlike production intent. | Medium | FIXED locally/CI (init script, test `test_database_role_is_not_privileged`). On Neon: verify after Apply. |
| F5 | `hostname-admin` does NOT restrict access to the Admin Console/REST API (verified: both hosts answer identically). Render has no inbound IP allow-list for web services, so the Admin Console is reachable on the public host, protected only by Keycloak authentication. | Medium | OPEN, owner decision: (a) accept with strong master admin + MFA and a removed bootstrap admin; (b) put an access proxy (e.g. Cloudflare Access) in front on a custom domain; (c) private Render service plus a thin public edge (extra cost). Management port 9000 is NOT published (verified: /metrics and /health return 404 on the public port). |
| F6 | JWKS is served `Cache-Control: no-cache`; resource servers must cache. | Info | Documented in the token contract. |
| F7 | Neon projects always include a default database and an owner role in `neon_superuser`. They exist only inside the dedicated Identity project; Keycloak uses the unprivileged `keycloak_db_user`. | Info | Verify after Apply that Keycloak connects only as `keycloak_db_user`. |
| F8 | Neon Free suspends compute after 5 minutes idle: the first query after suspend is slow and pooled connections drop. | Medium (availability) | OPEN: needs a reconnect test against the real endpoint; paid Neon plans can disable suspension. |
| F9 | Phone OTP: `SingleUseObjectProvider.remove()` returns an immutable map; mutating it raised `UnsupportedOperationException` on the first wrong code (found by the integration test, hidden by a mutable test double). | Medium | FIXED + test double made immutable |
| F10 | `EnvironmentDependentProviderFactory.isSupported` is evaluated at Keycloak BUILD time (no runtime env), silently disabling the test endpoint; environment checks must be per request or at start. | Low | FIXED (runtime check) |
