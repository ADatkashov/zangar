# Identity runbooks (one section per alert in `monitoring/alerts.yml`)

General: check `https://<host>/health/ready` (503 = database unreachable), Render logs (no phone numbers or codes are logged), the Grafana dashboard `monitoring/grafana-dashboard.json`. Never paste tokens, codes or phone numbers into tickets.

## IdentityDown / IdentityRestarts
1. Render dashboard -> service events: OOM (2 GB limit; measured peak RSS 874 MiB) or failed deploy?
2. `/health/ready`: 503 -> Neon problem (Neon status, compute suspended on Free plan, credentials rotated). Rotate/repair: run `Identity DB Provision` (`rotate`).
3. Bad image: run `Identity Deploy` with the previous digest (rollback; schema compatibility must be confirmed, Keycloak does not support downgrades across migrations).
## IdentityDbPoolWaiting
Pool max 10 (`KC_DB_POOL_MAX_SIZE`). Check slow Neon queries/cold start (Free plan suspends after 5 min idle: first requests slow). Raise the pool only after checking Neon connection limits.
## IdentityTokenLatencyHigh / IdentityHeapHigh
CPU-bound hashing (PBKDF2) on 1 vCPU: check login rate. Scale the Render plan only with owner approval (cost).
## IdentityLoginFailuresSpike / IdentityBruteForceLockouts / IdentityOtpVerificationFailuresSpike
Credential stuffing or OTP guessing. Brute-force protection and per-phone/IP OTP limits already apply. Look at the spike by client (`keycloak_user_events_total` labels), consider tightening `otp.rate.ip.hour`, and, behind Cloudflare, add a rate-limit rule on `/realms/zangar/login-actions/*`.
## IdentityRefreshFailures
Refresh-token reuse detection rejects the second use of a token: spikes after a client release usually mean a client without single-flight refresh (SDK bug). Check the client version first.
## IdentitySmsDeliveryFailing / IdentitySmsCircuitOpen
Provider outage or credentials/balance problem. The circuit opens after 5 consecutive failures for 30 s and then probes. Users see "delivery failed" and keep their cooldown. Switch provider only with owner approval. Fake SMS is refused outside local/dev/test.
## IdentitySmsSpendLimitHit / IdentitySmsRejectedDestinations (SMS pumping)
1. Compare `zangar_otp_requests_total{result="sent"}` with real registrations. A spike without logins = pumping.
2. Defaults: allow-list `+7`, 200 SMS/h overall, 150/h per country prefix, per-phone 5/h, per-IP 20/h. They are env settings (`ZANGAR_SMS_*`), bounded 1..10000.
3. Do NOT raise limits during an attack. Block the abusive range at Cloudflare, keep the allow-list narrow.
## IdentityOtpRateLimited
Normal during attacks or buggy clients that resend aggressively; verify the app respects the resend cooldown.
## Secrets rotation
`Identity DB Provision` (rotate): new `keycloak_app` password straight into Render; Render restarts the service. `Identity Render Secrets` (force): new OTP pepper (invalidates in-flight codes only).
