# Load evidence
TESTED harness only. Node 24.22.3, `node scripts/reliability/load.mjs smoke` ran 4 concurrent clients × 3 rounds against an in-process synthetic HTTP server. 12 requests, 0 failures, p95 67.42 ms including cold client setup. No capacity conclusion.

Run Node 22+ in an isolated network namespace without external routes, proxies or provider credentials. Bind disposable Home to loopback 8080 with fake delivery and local Postgres/Identity. Node uses built-in fetch and WebSocket with no new dependencies. Run `ISOLATED_LAB=yes node scripts/reliability/load.mjs catalog 100` and capture aggregate stdout. Increase to 500, 1000 and 5000 only after verifying generator CPU, sockets, Hikari pending connections, error rate and pending outbox age. Stop on saturation.
- orders requires FIXTURES pointing outside Git to a temporary JSON array, one entry per user with local consumer/business/pro tokens, unique key, booking (CreateBooking body), specialistId and nonoverlapping slots. Tests bearer authorization, create, confirm, assign, accept without retries. Never reuse a database between trials.
- reconnect opens three waves of raw WebSocket handshakes. STOMP authorization and replay from #999 still require a dedicated authenticated lab scenario.
- recovery runs 30 catalog waves. Stop and restart only the disposable backend between waves. Preserve failed rounds and compare time to first consistently successful wave.

BLOCKED for service measurements, OTP login, push drain, pool sizing and failover evidence pending seeded offline lab. No DEV or PROD traffic.
