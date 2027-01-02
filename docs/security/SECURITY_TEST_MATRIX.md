# Security test matrix

Test files present on this branch (2026-12-29). They were **not run while writing this file**; see
`IMPLEMENTATION_STATUS.md` and CI for results. No deployed-environment penetration test exists.

Prefixes: HS = `services/home-services/src/test/java/com/zangar/homeservices/`, BY =
`services/beauty/src/test/java/com/zangar/beauty/`, FF = `services/feature-flags/src/test/java/com/zangar/featureflags/`,
ID = `platform/identity/`, BFF = `apps/zangar_control/bff/src/test/java/com/zangar/control/`,
PKG = `packages/zangar_identity/test/`.

| Area | Test file | Proves | Gaps |
|---|---|---|---|
| Token validation | HS `security/JwtValidationTest`, BY `security/JwtValidationTest`, FF `security/JwtValidationTest` | signature, issuer, audience, expiry, algorithm and client checks | live JWKS outage per service |
| HTTP authentication | HS and BY `ApiSecurityTest`, HS `ApiDocsGateTest` | 401/403, Control audience, public routes | deployed configuration |
| Endpoint declares a role | HS and BY `EndpointAuthorizationGuardTest` | every handler has a role; Control needs a permission | no equivalent for Feature Flags |
| Operator permissions | HS `ControlPermissionMatrixTest`, `OperatorRbacTest`; BY `ControlOperatorApiTest` | per-role allow and deny, immediate deactivation, audit append-only | city scoping; MFA enforcement |
| Company tenancy | HS `PartnerSecurityMatrixTest`, `PartnerMembersApiTest`, `SecurityDefectsApiTest`; BY `AppointmentApiTest`, `MediaApiTest` | role matrix, cross-tenant refusal | systematic cross-tenant sweep of every read |
| Own sessions and credentials | HS `AccountSecurityApiTest`, `account/infrastructure/IdentityAdminSessionRevokeTest` | own items only, protected credential | session end against real Keycloak from the service |
| Account deletion | HS `AccountDeletionSweeperTest` | due requests run once, failures isolated | coverage of all personal-data tables |
| Security events, incidents, fraud | HS `SecurityTrustApiTest` | member removal, append-only bounded events, incident lifecycle, monitor-only rules | alerting; load |
| Rate limits | HS `web/WriteRateLimitFilterTest`, `web/PublicReadRateLimitFilterTest` | per-caller and global budgets | multi-instance and proxy behaviour |
| DB least privilege | HS `MigrationRoleIsolationTest`, BY `RuntimeGrantsTest`, ID `tests/test_db_privileges.py` | runtime role cannot run DDL or escalate | verification on live databases |
| Production guard | HS and BY `security/ProductionConfigGuardTest` | unsafe `prod` settings refuse to start | no `prod` environment |
| Payment webhooks | HS `PaymentsWebhookTest`, `payments/domain/PaymentWebhookSignatureTest` | HMAC, amount, replay, body cap | real provider |
| Photos | HS `PhotoApiTest`, `media/infrastructure/S3PhotoStorageTest` | ownership, confirmation, content check | metadata stripping, malware |
| Realtime | HS `RealtimeApiTest` | delivery isolation, token expiry, removed member | abuse at scale |
| Client privacy in Control | HS `ControlClientsApiTest`, `ControlCatalogRbacTest` | limited fields, address permission, audited block | export review |
| Realm policy | ID `tests/test_policy.py` | unsafe realm settings refused | live drift |
| Sign-in and codes | ID `tests/test_identity.py`, `test_phone_otp.py`, `test_native_otp.py`, `sms-otp/src/test` | PKCE, rotation, limits, no takeover, no secrets in logs | real SMS provider, real proxy chain |
| Sessions, recovery, phone change | ID `tests/test_sessions.py`, `test_recovery_codes.py`, `test_phone_change.py` | revocation, second factor, safe change | device loss flow |
| Admin plane and audit | ID `tests/test_admin_guard.py`, `test_admin_exposure.py`, `test_audit.py`, `test_account_console.py` | guard, events without secrets | exposure test against the deployed origin |
| Control Web | BFF `ControlWebTest`, `IdleSessionFilterTest`, `RevokeOnSessionEndTest`, `RealtimeRelayTest` | token checks, headers, idle and sign-out | Content-Security-Policy, browser E2E |
| App session handling | PKG `session_test.dart`, `native_phone_test.dart`, `passkeys_test.dart`, `pkce_config_test.dart` | PKCE, single-flight refresh, fail-closed sign-in | real devices, keystore behaviour |
| Feature flags | FF `FeatureFlagsApiTest` | role and audience, fail-closed unknown key, audited change | operator permission |

## Automated scans

| Scan | Workflow | Gap |
|---|---|---|
| Secrets | `secret-scan.yml` | does not rotate |
| Java dependencies | `dependency-scan.yml` | Dart and other ecosystems not covered here |
| Images | image workflows (scan, SBOM, signing) | per-service coverage unverified |
| Restore drill | `database-dr.yml` | synthetic local data only |

SAST, DAST and mobile application security testing in CI **[not implemented]**.
