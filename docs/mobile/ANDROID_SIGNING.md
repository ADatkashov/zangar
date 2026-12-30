# Android release signing

Client, Business, Pro and Control share one rule, in `scripts/android/release-signing.gradle`:

| Build | Signed with |
| --- | --- |
| debug / profile | Android debug key (unchanged) |
| release APK with `--dart-define=ZANGAR_ENV=DEV`, no keystore configured | debug key (DEV sideloading, CI DEV APKs) |
| any release build with a keystore configured | that keystore |
| any other release APK, or any app bundle, without a keystore | the build fails |

An incomplete or wrong configuration (missing value, absent file, wrong password or alias, the Android debug
certificate) fails the release build; it never falls back to the debug key. `flutter run --release` and
`flutter build apk --release` therefore need `--dart-define=ZANGAR_ENV=DEV` on a developer machine.

## Owner actions (once)

1. Create one upload key per app, outside the repository (`keytool` asks for the password, do not pass it on the
   command line):

       for app in client business pro control; do
         keytool -genkeypair -v -keystore "$HOME/zangar-keys/zangar-upload.p12" -storetype PKCS12 \
           -alias "zangar-$app-upload" -keyalg RSA -keysize 4096 -validity 10000
       done

   The alias must be `zangar-<app>-upload`. PKCS12 uses one password for the keystore and its keys.
2. Back up the keystore file and its password in two separate places you control (for example a password manager
   and an offline encrypted copy). Never send them through chat, e-mail or an issue.
3. In GitHub, Settings, Environments, create `android-release`: add yourself as required reviewer and restrict
   deployment branches to `main`. Create it before the first run, otherwise GitHub creates it unprotected.
4. Environment secrets:

   | Name | Value |
   | --- | --- |
   | `ANDROID_KEYSTORE_BASE64` | output of `base64 -w0 zangar-upload.p12` |
   | `ANDROID_KEYSTORE_PASSWORD` | the keystore password |
   | `ANDROID_KEY_PASSWORD` | only if a key has its own password (not the case with PKCS12) |

5. Variables (environment or repository; they are public configuration): `PROD_IDENTITY_ISSUER`,
   `PROD_HOME_SERVICES_URL`, `PROD_BEAUTY_URL`, `PROD_KUNDE_WEB_URL`, `PROD_KUNDE_SEARCH_URL`, `PROD_KUNDE_ROUTING_URL`,
   `PROD_KUNDE_TILE_URL` (HTTPS, not DEV; the same values the iOS PROD workflow uses), and optionally
   `PROD_GOOGLE_SERVICES_JSON` (the `google-services.json` of a PROD Firebase project with the four packages).
   Without it the DEV config is removed and push is disabled in the release build.
6. Google Play: enroll each app in **Play App Signing**. Google then holds the app signing key, and the keys above
   are upload keys that can be reset through Play support if lost or leaked. Register the app signing and upload
   certificate fingerprints (Play Console, App integrity) in Firebase and in the Google Cloud API key restrictions.

## Building

Actions, "Android release", run from `main`, choose the app and type `BUILD-PROD`. The workflow needs a green main,
then produces a signed `app-release.aab` with its checksum, kept for 3 days, and prints the certificate
fingerprints in the run summary. It publishes nothing: uploading to Play is your manual step. Without the secrets
the run stops with "Android release signing is not configured".

The repository's workflow artifacts can be downloaded by others who can read it, so only the bundle (not directly
installable) is uploaded, never a signed APK and never the keystore.

The package ids are `kz.zangar.zangar_<app>`. They become permanent with the first Play upload: confirm them first.

## Local release build

Set `ZANGAR_ANDROID_KEYSTORE_PATH`, `ZANGAR_ANDROID_KEYSTORE_PASSWORD`, `ZANGAR_ANDROID_KEY_ALIAS` (and
`ZANGAR_ANDROID_KEY_PASSWORD` if different), or create the untracked `apps/zangar_<app>/android/key.properties`
with `storeFile`, `storePassword`, `keyAlias`, `keyPassword`. Any `ZANGAR_ANDROID_*` variable makes the file ignored.
Keep the keystore itself outside the repository. With a keystore configured it also signs DEV release builds.
