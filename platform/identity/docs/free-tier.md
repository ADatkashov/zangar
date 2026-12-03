# Identity on free infrastructure (strategy since 2026-12-02)

Owner decision: **no paid infrastructure at this stage**. Terraform refuses any Render plan other than `free` (`render_plan` validation); nothing paid is created without a separate written approval.

## Targets and limits
| Component | Free tier | Limits that matter |
|---|---|---|
| Render web service `free` | 512 MB RAM, 0.1 CPU, no swap | sleeps after ~15 min without inbound traffic; wake-up = cold process start; 750 instance-hours/month per workspace |
| Neon `free` (project `zangar-identity-dev`, role `keycloak_app`) | 0.25 CU | compute suspends after 5 min idle (first query pays the resume); about 400 compute-hours/month, so an always-on keep-alive would exhaust it |
| GHCR | free | the image is private: Render needs a read-only registry credential (free) or the package may be made public (no secrets inside) |
| GitHub Actions | free | rate limits from Maven Central / mirror.gcr.io (429) are handled by retries and caches |

## Is Keycloak viable on Render Free? Yes, measured (CI emulation, not Render itself)
Method: real production-style image, real PostgreSQL, Docker limits `memory=512m`, `memswap=512m` (no swap), `cpus=0.1` (`local/compose.free.yml`, the same JVM flags as Terraform), test `tests/test_free_tier.py` in `Identity Extended`.
Run **46974640621** (job "Render Free viability", head 03f7a2a lineage + metaspace fix):
| Measurement | Result |
|---|---|
| First start to `/health/ready` | 118 s |
| Cold start after process restart (= wake from sleep) | 114 s |
| Phone OTP sign-in incl. code exchange (PKCE S256) | 10.8 s (also 10.8 s right after waking) |
| Refresh with rotation | 0.6 s; the previous refresh token is rejected |
| Logout | revokes the session (refresh token stops working) |
| Session created before the restart | refreshes after the restart (sessions are in PostgreSQL) |
| Memory | peak **367 MiB** of 512 (72%), current 363 MiB, no OOM kill, 0 container restarts |
Second independent run **46976077622** (final head 256bed8): ready 86 s, wake 89 s, login 7.6 s (9.0 s after wake), refresh 0.6 s, peak **370 MiB**, no OOM, 0 restarts. Variation between runs is about +/-30% in time (shared GitHub runners); the memory peak is stable (367-370 MiB).
Not covered by the emulation: Neon latency/suspend/resume and TLS verify-full from Render's network, Render's own scheduling and CPU burst behaviour, concurrency beyond one user. These are re-measured on the real deployment (see NEXT_TASK).

## What was tuned (no security mechanism removed)
`JAVA_OPTS` replaces kc.sh's defaults (G1): `-XX:+UseSerialGC`, `MetaspaceSize 96m / MaxMetaspaceSize 176m`, `ReservedCodeCacheSize 40m`, `MaxDirectMemorySize 32m`, `-Xss384k`, `TieredStopAtLevel=1`, `ExitOnOutOfMemoryError`; `JAVA_OPTS_KC_HEAP=-Xms48m -Xmx144m`; `MALLOC_ARENA_MAX=2`; DB pool 1..5; HTTP pool 24 threads. Brute-force protection, PKCE, redirect validation, TLS/hostname checks, MFA for operators and the admin guard stay on.
Failures found by the experiment (kept as lessons): mixing `-XX:+UseSerialGC` with kc.sh's default G1 aborts the JVM ("Multiple garbage collectors selected"); `MaxMetaspaceSize=112m` killed Keycloak with `OutOfMemoryError: Metaspace` after 79 s (Infinispan/JGroups load many classes); a first version of the CI step even reported green while the test failed (missing `pipefail`).

## Consequences of the free tier (accepted)
- First request after idle takes about 2 minutes (Render wake + Keycloak boot + possibly Neon resume). Apps and the SDK must show a "waking up" state and use long timeouts for the first call on DEV.
- A keep-alive ping is deliberately NOT used: it would burn Neon's monthly compute hours.
- One instance only; the embedded cache is not clustered (fine for DEV, not an option for PROD).
- Free Render offers no SSH or persistent disk: all state lives in Neon; configuration changes go through Terraform / the workflows.

## If Render Free becomes unstable (alternatives, all free, none created)
1. Oracle Cloud Always Free ARM VM (up to 4 OCPU / 24 GB): strongest, but account approval and idle-reclaim rules apply; you own OS, TLS and backups.
2. Google Cloud Run free quota (scale to zero, 2 GB possible) with the same image: cold start similar, needs a billing account on file.
3. Fly.io has no free tier for new accounts; Railway has no always-free tier: not free.
4. A home/office machine with Cloudflare Tunnel: free, depends on your uptime.
Switching hosts does not change the image, realm-as-code or the database (Neon).

## Real Render Free measurements (2026-12-03, run 47033792599, origin zangar-identity-dev.onrender.com)
| Measure | Result |
|---|---|
| First request after 17 min idle (no keep-alive) | 99.3 s (HTTP 200); session from before sleep still refreshed; sign-in after wake 9.3 s |
| Warm discovery | 3.0 s |
| Phone OTP sign-in (Fake SMS) | 10.4 s |
| Refresh with rotation | 0.51 s |
| Concurrent sign-ins 1 / 3 / 5 / 10 | 1.2 / 3.6 / 4.3 / 7.1 s wall, 0 failures |
| RAM (Render metrics) | 247-420 MB of 512 MB; no OOM/unexpected restart observed |
| CPU | peak 0.036 of 0.1 CPU |
SDK and apps must therefore allow ~100 s for the first request (IdentityWarmUp does: 120 s first attempt, bounded backoff, cancel, localized waiting text).
