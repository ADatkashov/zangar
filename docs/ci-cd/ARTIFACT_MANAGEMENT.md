# Artifacts

## What CI publishes today

- DEV APKs from the four app workflows (artifact per run, commit given by the run).
- Service images from `*-image.yml`, published by digest with signature and attestation; deploy workflows verify the
  signature, the workflow identity and that the commit is on `main`.
- Android release bundles from the manual `android-release.yml`.

The APKs CI drives on the emulator (Control smoke, DEV captures of every app) are built separately with Impeller off
(`zangar-<app>-emulator-apk`, 14 days); the distributed APK is `zangar-<app>-dev-apk`
([Android reliability](ANDROID_RELIABILITY.md)).

## Release manifest

`scripts/ci/artifacts.py` writes and verifies a manifest (component, version, environment, commit, run, size and
SHA-256 per file) and refuses mixed commits, changed or missing files. The four app workflows put
`release-manifest.json` next to the DEV APK, and the emulator job verifies it against its own checkout before
installing. Service images are covered by their signatures; Android release bundles carry no manifest yet, and
`dev-app-login-capture.yml` does not verify one.

```
python3 scripts/ci/artifacts.py create --component client --version 1.4.0 --environment dev -o out/release-manifest.json out/app.apk
python3 scripts/ci/artifacts.py verify out/release-manifest.json --commit "$SHA" --environment dev
```
