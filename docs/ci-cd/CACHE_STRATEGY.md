# CI cache strategy

GitHub Actions cache only (10 GB per repository, no paid storage). Caches written by a pull request are visible
to that pull request only; caches written on `main` are readable by pull requests.

| Cache | Where | Key | Notes |
|---|---|---|---|
| Flutter SDK and pub | `subosito/flutter-action` `cache: true` in app and package pipelines | Flutter version, `pubspec.lock` hash | |
| Gradle | `gradle/actions/setup-gradle` (services, template, db-routing); `setup-java` `cache: gradle` (identity) | build files and wrapper | |
| iOS Swift Package Manager, CocoaPods | `.github/actions/ios-flutter-setup` | app `pubspec.lock` | iOS stream |
| Keycloak image layers | `identity-stack` action, `type=gha,scope=identity-keycloak` | layer content | `identity-image.yml` PR build reads it and never writes |
| Terraform providers | `terraform.yml` | OS, Terraform version, lock files | `init -lockfile=readonly` still verifies checksums |
| Trivy database | `identity.yml` | rolling | download is rate limited |

## Rules

- **Publish jobs read no build cache.** Signed images are built from source; a test enforces it.
- No secrets, state files or credentials in any cached path.
- Keys include the lock file or tool version, so a changed dependency set cannot reuse a stale entry silently.

## Deliberately not cached

- Service image layers: the Dockerfiles download dependencies in the same layer that compiles `src`, so a layer
  cache would miss on most relevant changes. The measured PR build is about 70 s (Home Services image), and
  `mode=max` exports would compete with Flutter and Gradle caches for the 10 GB quota.
- Trivy database outside Identity: the scan step takes 12 to 36 s.

## Known duplication, not changed

`home-services.yml` and `home-services-image.yml` both build and scan the image on the same commit (about 36 s
and 70 s). Removing either changes what the required gate proves. Image workflows also rebuild in `publish`
instead of promoting the scanned image; fixing that belongs to the image publish integrity work.
