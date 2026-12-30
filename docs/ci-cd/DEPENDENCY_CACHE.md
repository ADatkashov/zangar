# Java dependencies and Maven Central throttling

The Java services build with Gradle and download from Maven Central, which answers `429` under load.

## Image builds (Home Services, Beauty, Feature Flags)
1. The Dockerfile copies only the build files and runs `scripts/ci/resolve-dependencies.gradle`, then copies sources.
   The dependency layer changes only with `build.gradle`, `settings.gradle`, the wrapper or these two scripts.
2. The image workflow's `build` job stores the layers in the GitHub Actions cache (`type=gha`, one scope per service).
   Only runs that are not pull requests write it; pull requests read it.
3. `scripts/ci/gradle_retry.sh` repeats a command only for download failures (`429`, `5xx`, timeouts, broken
   connections): 6 attempts, 20 s doubling to 240 s, plus jitter. Compilation and test failures end at once.

Checked on 2026-12-30 (Home Services, local, isolated Gradle home): after the resolve step alone,
`bootJar --offline` succeeds.

## Cache safety
The `publish` job reads no cache and builds from a clean builder (`tests/test_ci_graph.py`), so a poisoned cache
cannot reach a published image. A cache entry is scoped by GitHub to its branch; a pull request cannot write what
`main` reads.

## What this does not cover
- **The publish job still downloads everything** and can fail on `429` after its retries. CI recovery never re-runs a
  publishing run by itself; re-run the failed job by hand. Letting publication read a cache would remove this but
  weakens the protection above: an owner decision, not made.
- The first build after a change of the build files downloads everything again.
- Keycloak image and `templates/spring-service` keep their own inline retry (their build context has no `scripts/`).
- No paid proxy or repository manager is used.
