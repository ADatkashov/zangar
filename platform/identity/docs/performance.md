# Identity performance and sizing (local measurements, 2026-12-01)

Method: production-style image (optimized build, OTP SPI, theme), Docker limits **1 CPU / 2 GiB** (= Render `standard`), PostgreSQL 17 in a sibling container (no network latency, unlike Neon), load generator on the same host (competes for CPU, so numbers are conservative for CPU and optimistic for network), fake SMS. Script: `tests/perf.py`. These are single-run indicative numbers, not a capacity guarantee.

| Metric | Result |
|---|---|
| Image size | about 760 MB |
| Warm restart to ready (`/health/ready`) | 21 s (1 CPU); first start after a deploy also runs schema migration (longer, not measured on the final image) |
| Idle | RSS 446-560 MiB; JVM heap used 112-140 MB (heap max 1397 MB = 65% of the limit); non-heap 184-245 MB; DB pool connections 4-17; CPU about 1% |
| Native/other memory (RSS - heap - non-heap) | about 150-200 MB (thread stacks, direct buffers); not measured with NMT (JRE image has no `jcmd`) |
| Phone login (authorize, phone, SMS code, token), 16 concurrent workers, CPU saturated | about 33 logins/s; latency p50 0.34 s, p95 0.61 s, p99 0.74 s; peak RSS 874 MiB, heap 359 MB, 19 DB connections. Failures after 1500 logins are the per-phone limit (300 test numbers x 5 SMS/hour) working as designed |
| Token refresh, 16 workers | about 141 refreshes/s; p50 0.10 s, p95 0.23 s, p99 0.36 s; 0 errors |
| After load (idle again) | RSS 874 MiB, heap 359 MB (not yet collected), no DB connection waiters |
| PostgreSQL stopped for 8 s | discovery and JWKS keep answering 200 (cached), refresh and new logins fail (500), `/health/ready` 503; recovery 5.3 s after PostgreSQL returned, no Keycloak restart |

## Is 2 GB enough for DEV?
Yes with headroom: peak RSS 874 MiB (43%) under saturating load. **512 MB with the default JVM settings is not viable** (idle RSS 446-560 MiB with `MaxRAMPercentage=65`). SUPERSEDED for the free-tier strategy: with an explicit JVM budget (Serial GC, heap 144m, metaspace 176m) Keycloak ran under 512 MB / 0.1 CPU with a 367 MiB peak (run 46974640621, see free-tier.md). CPU (1 core) is the bottleneck before memory: about 33 logins/s or 140 refreshes/s per instance, which is far above DEV needs; PROD scales horizontally (2+ instances, shared PostgreSQL).
Not measured: real Neon latency and cold start (Free suspends compute after 5 minutes: first query pays the resume time), concurrent session count in the thousands, multi-instance cache behavior.

## Cheaper hosting alternatives (no resource created; prices are unverified list-price estimates, confirm before deciding)
| Option | Rough monthly | Notes |
|---|---|---|
| Render `standard` (2 GB / 1 CPU), owner's target | about USD 25 | simplest with the existing Terraform provider; no inbound IP allow-list for the admin console |
| Render `starter` (512 MB) | about USD 7 | rejected: below measured idle RSS |
| Small VPS (e.g. 2 vCPU / 4 GB at an EU provider) running Docker | roughly EUR 4-8 | cheapest, more capacity; you own OS patching, TLS, backups, restarts, no Terraform provider coverage in this repo yet |
| Fly.io / Railway container (2 GB) | roughly USD 10-20 | usage-based; verify egress and always-on cost |
| Serverless/scale-to-zero | n/a | not suitable: Keycloak cold start is 20 s+ and sessions are stateful |
