# ZANGAR token contract (v1)

Changing this file selects every consumer pipeline (affected-components rule for `platform/identity/contract/`).

| Claim | Rule |
|---|---|
| `iss` | `https://<identity-host>/realms/zangar-<env>`; exactly one issuer per environment |
| `sub` | stable Keycloak user id. Business identity key = (`iss`,`sub`). Never phone/email/username |
| `aud` | contains `zangar-api`; Control tokens additionally `zangar-control-api` |
| `azp` | the OIDC client (`zangar-client`, `zangar-business`, `zangar-pro` or `zangar-control`); services may restrict (`OIDC_ALLOWED_CLIENTS`) |
| `roles` | platform roles only (`consumer`,`business`,`pro`,`control`); tenant/organization data is never in the token |
| `exp`/`nbf` | access token ≤ 300 s |
| absent | `org_id`, phone, email, `realm_access`, `resource_access`, `offline_access` |

Validation (Spring template `SecurityConfig.validator`): RS256 signature via JWKS, issuer, audience, exp/nbf, non-blank `sub`, optional `azp`. 401 = missing/invalid token, 403 = valid token, insufficient authority. Authorization of a concrete resource and organization is always re-checked by the owning service. Access tokens may outlive logout/revocation by up to 5 minutes.
