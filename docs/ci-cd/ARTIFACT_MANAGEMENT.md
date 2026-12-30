# Artifacts

## What CI publishes today

- DEV APKs from the four app workflows (artifact per run, commit given by the run).
- Service images from `*-image.yml`, published by digest with signature and attestation; deploy workflows verify the
  signature, the workflow identity and that the commit is on `main`.
- Android release bundles from the manual `android-release.yml`.

The Control APK that CI launches on the emulator is built separately with Impeller off
(`zangar-control-emulator-apk`, 3 days); the distributed APK is `zangar-control-dev-apk`
([Android reliability](ANDROID_RELIABILITY.md)).

## Release manifest: available, not wired

`scripts/ci/artifacts.py` writes and verifies a manifest (component, version, environment, commit, run, size and
SHA-256 per file) and refuses mixed commits, changed or missing files. **No workflow calls it yet**, so APK hand-over
still relies on the run's commit ([PR management](PR_MANAGEMENT.md), release readiness).

```
python3 scripts/ci/artifacts.py create --component client --version 1.4.0 --environment dev -o out/release-manifest.json out/app.apk
python3 scripts/ci/artifacts.py verify out/release-manifest.json --commit "$SHA" --environment dev
```
