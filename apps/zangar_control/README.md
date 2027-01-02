# ZANGAR Control

Native builds use the Identity SDK with client `zangar-control` and callback
`zangar-control://callback`. Web uses a same-origin Spring server (ADR-007).
Home Services remains responsible for authorization of each operation.

## Build and test Web

Run from this directory with the Flutter version pinned in control-app.yml,
Chrome and Java 21.

```sh
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter test --platform chrome test/web_session_test.dart
flutter build web --release --no-web-resources-cdn --dart-define=ZANGAR_ENV=DEV
../../services/home-services/gradlew -p bff test bootJar
java -jar bff/build/libs/control-web-0.1.0.jar
```

Build Flutter before packaging the server. The jar serves the compiled assets
at the origin root. CI uploads the jar and a separate Android DEV APK.
Configuration and deployment remain external.

## Runtime prerequisites

Set HTTPS URLs without trailing slashes for `CONTROL_WEB_ORIGIN` (public origin,
no path), `ZANGAR_ISSUER` (Keycloak realm) and `ZANGAR_HOME_SERVICES_URL`
(service base). `ZANGAR_BEAUTY_URL` (Beauty service base) is optional: with it the
BFF relays `/beauty/api/v1/control/**` and `/beauty/api/v1/catalog/categories` with
the same session, CSRF and token checks; without it those paths answer 404 and the
console has no Beauty direction. Android builds take the same value as a dart-define.
`ZANGAR_FLAGS_URL` (feature-flags service base) is optional in the same way: with it
the BFF relays `GET`/`PUT` of `/flags/api/v1/control/feature-flags` and the console
shows Feature Flags. That service must accept the `zangar-control-web` party.
The Beauty service must accept the `zangar-control-web` authorized party. Inject `CONTROL_WEB_OIDC_SECRET` at server runtime from a
secret manager. Keep it out of Flutter, source control, logs and artifacts.

The server sends a Content-Security-Policy (`SecurityHeaders`). `CONTROL_WEB_MEDIA_ORIGINS` (photo and logo
storage, default `https://*.r2.cloudflarestorage.com`) and `CONTROL_WEB_MAP_ORIGINS` (map style and tiles, default
the KUNDE Maps SDK origins) are comma-separated HTTPS origins it may load from. The MapLibre URL in the policy
must follow the version pinned by `maplibre_gl_web`.

Register a separate confidential client `zangar-control-web` with authorization
code, PKCE S256, client_secret_basic and the exact redirect
`<CONTROL_WEB_ORIGIN>/login/oauth2/code/control`. Require staff MFA on the
Identity side. Configure both audiences `zangar-api` and `zangar-control-api`,
realm role `control` and the authorized party allowlist in Home Services where
applicable. Serve via HTTPS. Sessions are in memory, so use a single instance
until shared session storage is available. Session inactivity timeout is 30 min.
POST /logout ends the local session. Identity SSO may remain active.

## Evidence for slot 001

[Before](../../docs/control/captures/001-before.png) and
[first pass](../../docs/control/captures/001-round1.png) are Flutter test captures.
Release Chromium against a local jar returned 401 from GET /control/session
and rendered [RU desktop](../../docs/control/captures/001-web-ru.png),
[KK tablet](../../docs/control/captures/001-web-kk.png) and
[EN phone](../../docs/control/captures/001-web-en.png).
Compared with ref-034, the shared brand mark, drawing, type weight and card
height differ. Identity owns password, recovery and MFA. Authenticated DEV
testing still requires the registered client, approved origin and credentials.

## Render DEV

Build from the repository root with `apps/zangar_control/Dockerfile`. Use the free Frankfurt web plan, health check `/`, and manual deploys from reviewed commits. The runtime reads Render's PORT and RENDER_EXTERNAL_URL. Set ZANGAR_ISSUER and ZANGAR_HOME_SERVICES_URL to the DEV endpoints. The container serves only the public sign-in shell in the absence of CONTROL_WEB_OIDC_SECRET. Login returns 503 and private requests return 401. No credentials are bundled.

Provision the confidential client as above before adding CONTROL_WEB_OIDC_SECRET through the Render secret settings. Do not enable public registration. Verify the exact HTTPS callback origin and both audiences before testing. Roll back to setup mode by removing only that secret and redeploying.

Owner-approved exception for a single directly created free service. Import the existing Render service ID into the DEV Terraform state before any Terraform management. Do not create a duplicate service or apply a plan with replacements.

### Existing DEV Identity

Use the manual **Control Web DEV Identity** workflow on main with the protected dev environment. It checks the existing DEV operator flow and binds only the confidential Web client to that flow, with no native OTP grant, self-registration or SSO shortcut. The DEV operator exception in ADR-007 is for test accounts only. Do not apply this workflow to production. The callback is https://zangar-control-dev.onrender.com/login/oauth2/code/control.

The workflow synchronizes the client secret directly to the BFF on Render. It appends the Web authorized party to Home Services while retaining all mobile IDs. Verify the active deployments and restart the same revisions if the provider has not restarted them. Verify the browser redirect, S256 challenge, operator form and anonymous API rejection before signing in. Never log the authorization URL with state, codes or tokens.
